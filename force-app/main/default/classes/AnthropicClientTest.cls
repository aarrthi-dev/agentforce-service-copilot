@IsTest
private class AnthropicClientTest {
    static CopilotSettings settings(Boolean fallbacks) {
        CopilotSettings s = new CopilotSettings();
        s.enableFallbacks = fallbacks;
        return s;
    }

    @IsTest
    static void buildsMessagesApiRequest() {
        LlmRequest req = new LlmRequest('system text', 'hello');
        req.tools = CaseCopilotService.actionTools();
        HttpRequest http = new AnthropicClient(settings(true)).buildRequest(req);

        Assert.areEqual(AnthropicClient.ENDPOINT, http.getEndpoint());
        Assert.areEqual('POST', http.getMethod());
        Assert.areEqual(AnthropicClient.API_VERSION, http.getHeader('anthropic-version'));
        Assert.areEqual(AnthropicClient.FALLBACK_BETA, http.getHeader('anthropic-beta'));
        Assert.isNull(http.getHeader('x-api-key'), 'API key must come from the named credential, not code');

        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(http.getBody());
        Assert.areEqual('claude-opus-5-5', body.get('model'));
        Assert.areEqual(16000, body.get('max_tokens'));
        Assert.areEqual('default', body.get('fallbacks'));
        Assert.areEqual('low', ((Map<String, Object>) body.get('output_config')).get('effort'));
        Assert.areEqual('auto', ((Map<String, Object>) body.get('tool_choice')).get('type'));
        Assert.isFalse(body.containsKey('temperature'), 'temperature is rejected by current models');
        Assert.areEqual(3, ((List<Object>) body.get('tools')).size());
    }

    @IsTest
    static void omitsFallbacksAndToolsWhenNotUsed() {
        HttpRequest http = new AnthropicClient(settings(false)).buildRequest(new LlmRequest('s', 'u'));
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(http.getBody());
        Assert.isNull(http.getHeader('anthropic-beta'));
        Assert.isFalse(body.containsKey('fallbacks'));
        Assert.isFalse(body.containsKey('tools'));
    }

    @IsTest
    static void parsesTextAndIgnoresThinking() {
        Test.setMock(HttpCalloutMock.class, new AnthropicMock().add(200, AnthropicMock.textBody('Summary here')));
        Test.startTest();
        LlmResponse res = new AnthropicClient(settings(true)).send(new LlmRequest('s', 'u'));
        Test.stopTest();
        Assert.areEqual('Summary here', res.text);
        Assert.areEqual(1200, res.inputTokens);
        Assert.areEqual(85, res.outputTokens);
        Assert.areEqual('claude-opus-5-5', res.model);
        Assert.isNotNull(res.latencyMs);
    }

    @IsTest
    static void parsesToolUse() {
        String body = AnthropicMock.messageBody(
            'tool_use',
            new List<Object>{
                new Map<String, Object>{ 'type' => 'text', 'text' => 'Two actions.' },
                new Map<String, Object>{
                    'type' => 'tool_use',
                    'id' => 'toolu_1',
                    'name' => 'escalate',
                    'input' => new Map<String, Object>{ 'reason' => 'Outage', 'rationale' => 'Many users' }
                }
            }
        );
        LlmResponse res = AnthropicClient.parse(body);
        Assert.areEqual(1, res.toolCalls.size());
        Assert.areEqual('escalate', res.toolCalls[0].name);
        Assert.areEqual('Outage', res.toolCalls[0].input.get('reason'));
    }

    @IsTest
    static void refusalBecomesFriendlyError() {
        try {
            AnthropicClient.parse(AnthropicMock.messageBody('refusal', new List<Object>()));
            Assert.fail('Expected LlmException');
        } catch (LlmException e) {
            Assert.isTrue(e.getMessage().contains('declined'));
        }
    }

    @IsTest
    static void retriesOverloadedOnceThenSucceeds() {
        AnthropicMock mock = new AnthropicMock()
            .add(529, AnthropicMock.errorBody('overloaded_error', 'Overloaded'))
            .add(200, AnthropicMock.textBody('ok'));
        Test.setMock(HttpCalloutMock.class, mock);
        Test.startTest();
        LlmResponse res = new AnthropicClient(settings(true)).send(new LlmRequest('s', 'u'));
        Test.stopTest();
        Assert.areEqual('ok', res.text);
        Assert.areEqual(2, mock.requests.size());
    }

    @IsTest
    static void serverErrorAfterRetryThrows() {
        AnthropicMock mock = new AnthropicMock().add(500, AnthropicMock.errorBody('api_error', 'boom'));
        Test.setMock(HttpCalloutMock.class, mock);
        Test.startTest();
        try {
            new AnthropicClient(settings(true)).send(new LlmRequest('s', 'u'));
            Assert.fail('Expected LlmException');
        } catch (LlmException e) {
            Assert.isTrue(e.getMessage().contains('temporarily unavailable'));
        }
        Test.stopTest();
        Assert.areEqual(2, mock.requests.size());
    }

    @IsTest
    static void authErrorIsNotRetriedAndPointsToCredential() {
        AnthropicMock mock = new AnthropicMock()
            .add(401, AnthropicMock.errorBody('authentication_error', 'invalid x-api-key'));
        Test.setMock(HttpCalloutMock.class, mock);
        Test.startTest();
        try {
            new AnthropicClient(settings(true)).send(new LlmRequest('s', 'u'));
            Assert.fail('Expected LlmException');
        } catch (LlmException e) {
            Assert.isTrue(e.getMessage().contains('external credential'));
        }
        Test.stopTest();
        Assert.areEqual(1, mock.requests.size());
    }

    @IsTest
    static void rateLimitAndBadRequestMessages() {
        HttpResponse tooMany = new HttpResponse();
        tooMany.setStatusCode(429);
        Assert.isTrue(AnthropicClient.describeError(tooMany).contains('rate limit'));

        HttpResponse bad = new HttpResponse();
        bad.setStatusCode(400);
        bad.setBody(AnthropicMock.errorBody('invalid_request_error', 'max_tokens too large'));
        Assert.isTrue(AnthropicClient.describeError(bad).contains('max_tokens too large'));

        HttpResponse garbage = new HttpResponse();
        garbage.setStatusCode(404);
        garbage.setBody('not json');
        Assert.areEqual('Claude API request failed (HTTP 404)', AnthropicClient.describeError(garbage));
    }

    @IsTest
    static void loadsSettingsFromDefaultRecord() {
        Copilot_Setting__mdt rec = Copilot_Setting__mdt.getInstance('Default');
        CopilotSettings s = CopilotSettings.load();
        Assert.areEqual(rec.Model__c, s.model);
        Assert.areEqual(rec.Effort__c, s.effort);
        Assert.areEqual(rec.Max_Tokens__c.intValue(), s.maxTokens);
        Assert.areEqual(rec.Enable_Fallbacks__c, s.enableFallbacks);
    }

    @IsTest
    static void timeoutBecomesFriendlyError() {
        AnthropicMock mock = new AnthropicMock().add(200, AnthropicMock.textBody('unused'));
        mock.throwTimeout = true;
        Test.setMock(HttpCalloutMock.class, mock);
        Test.startTest();
        try {
            new AnthropicClient(settings(true)).send(new LlmRequest('s', 'u'));
            Assert.fail('Expected LlmException');
        } catch (LlmException e) {
            Assert.isTrue(e.getMessage().contains('too long'));
        }
        Test.stopTest();
    }

    @IsTest
    static void emptyAnswersAreErrors() {
        try {
            AnthropicClient.parse(
                AnthropicMock.messageBody(
                    'max_tokens',
                    new List<Object>{ new Map<String, Object>{ 'type' => 'thinking', 'thinking' => '' } }
                )
            );
            Assert.fail('Expected LlmException');
        } catch (LlmException e) {
            Assert.isTrue(e.getMessage().contains('Max Tokens'));
        }
        try {
            AnthropicClient.parse(AnthropicMock.messageBody('end_turn', new List<Object>()));
            Assert.fail('Expected LlmException');
        } catch (LlmException e) {
            Assert.isTrue(e.getMessage().contains('empty answer'));
        }
    }
}
