/**
 * Calls the Claude Messages API (POST /v1/messages) through the Anthropic_API Named Credential.
 * The API key lives in the Anthropic External Credential (x-api-key header) and never in code.
 */
public with sharing class AnthropicClient implements LlmClient {
    @TestVisible
    static final String ENDPOINT = 'callout:Anthropic_API/v1/messages';
    @TestVisible
    static final String API_VERSION = '2026-10-21';
    @TestVisible
    static final String FALLBACK_BETA = 'server-side-fallback-2026-07-01';
    static final Integer TIMEOUT_MS = 120000; // Apex maximum, shared by ALL callouts in the transaction
    static final Integer MIN_RETRY_WINDOW_MS = 20000; // only retry if at least this much callout time is left
    static final Set<Integer> RETRYABLE = new Set<Integer>{ 500, 502, 503, 504, 529 };

    private final CopilotSettings settings;

    public AnthropicClient() {
        this(CopilotSettings.load());
    }

    public AnthropicClient(CopilotSettings settings) {
        this.settings = settings;
    }

    public LlmResponse send(LlmRequest request) {
        HttpRequest req = buildRequest(request);
        Long started = System.currentTimeMillis();
        HttpResponse res = sendOnce(req);
        // Apex cannot sleep, so retry transient server errors once immediately (429s are surfaced instead),
        // and only within what is left of the 120s per-transaction callout budget.
        Long elapsed = System.currentTimeMillis() - started;
        Integer remaining = TIMEOUT_MS - elapsed.intValue();
        if (
            RETRYABLE.contains(res.getStatusCode()) &&
            remaining >= MIN_RETRY_WINDOW_MS &&
            Limits.getCallouts() < Limits.getLimitCallouts()
        ) {
            req.setTimeout(remaining);
            res = sendOnce(req);
        }
        Long latency = System.currentTimeMillis() - started;
        if (res.getStatusCode() != 200) {
            throw new LlmException(describeError(res));
        }
        LlmResponse parsed = parse(res.getBody());
        parsed.latencyMs = latency;
        return parsed;
    }

    private static HttpResponse sendOnce(HttpRequest req) {
        try {
            return new Http().send(req);
        } catch (CalloutException e) {
            throw new LlmException(
                'Claude took too long to respond or could not be reached. Please try again in a moment.'
            );
        }
    }

    @TestVisible
    HttpRequest buildRequest(LlmRequest request) {
        Map<String, Object> body = new Map<String, Object>{
            'model' => settings.model,
            'max_tokens' => request.maxTokens != null ? request.maxTokens : settings.maxTokens,
            'system' => request.systemPrompt,
            'messages' => request.messages,
            // Opus 5.5 always thinks; effort is the speed/cost dial (temperature is not accepted).
            'output_config' => new Map<String, Object>{ 'effort' => settings.effort }
        };
        if (request.tools != null && !request.tools.isEmpty()) {
            body.put('tools', request.tools);
            // Forced tool_choice is rejected on this model family; steer from the prompt instead.
            body.put('tool_choice', new Map<String, Object>{ 'type' => 'auto' });
        }
        HttpRequest req = new HttpRequest();
        req.setEndpoint(ENDPOINT);
        req.setMethod('POST');
        req.setTimeout(TIMEOUT_MS);
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('anthropic-version', API_VERSION);
        if (settings.enableFallbacks) {
            // On a safety decline the API re-runs the request on a fallback model within the same call.
            body.put('fallbacks', 'default');
            req.setHeader('anthropic-beta', FALLBACK_BETA);
        }
        req.setBody(JSON.serialize(body, true));
        return req;
    }

    @TestVisible
    static LlmResponse parse(String body) {
        Map<String, Object> root = (Map<String, Object>) JSON.deserializeUntyped(body);
        LlmResponse out = new LlmResponse();
        out.model = (String) root.get('model');
        out.stopReason = (String) root.get('stop_reason');
        if (out.stopReason == 'refusal') {
            throw new LlmException('The AI model declined this request. Please handle this case manually.');
        }
        Map<String, Object> usage = (Map<String, Object>) root.get('usage');
        if (usage != null) {
            out.inputTokens = toInt(usage.get('input_tokens'));
            out.outputTokens = toInt(usage.get('output_tokens'));
        }
        List<String> texts = new List<String>();
        List<Object> content = (List<Object>) root.get('content');
        for (Object o : content == null ? new List<Object>() : content) {
            Map<String, Object> block = (Map<String, Object>) o;
            String type = (String) block.get('type');
            if (type == 'text') {
                texts.add((String) block.get('text'));
            } else if (type == 'tool_use') {
                out.toolCalls.add(
                    new LlmResponse.ToolCall(
                        (String) block.get('id'),
                        (String) block.get('name'),
                        (Map<String, Object>) block.get('input')
                    )
                );
            }
            // thinking and fallback blocks are intentionally ignored
        }
        out.text = String.join(texts, '\n').trim();
        if (String.isBlank(out.text) && out.toolCalls.isEmpty()) {
            throw new LlmException(
                out.stopReason == 'max_tokens'
                    ? 'Claude ran out of output tokens before answering. Raise Max Tokens in Copilot Settings.'
                    : 'Claude returned an empty answer. Please try again.'
            );
        }
        return out;
    }

    @TestVisible
    static String describeError(HttpResponse res) {
        Integer code = res.getStatusCode();
        if (code == 401 || code == 403) {
            return 'Claude API authentication failed. Check the API key on the Anthropic external credential.';
        }
        if (code == 429) {
            return 'Claude API rate limit reached. Please try again in a minute.';
        }
        if (code >= 500) {
            return 'Claude is temporarily unavailable (HTTP ' + code + '). Please try again shortly.';
        }
        String detail = '';
        try {
            Map<String, Object> err = (Map<String, Object>) ((Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                ))
                .get('error');
            detail = ': ' + (String) err.get('message');
        } catch (Exception e) {
            detail = '';
        }
        return ('Claude API request failed (HTTP ' + code + ')' + detail).left(255);
    }

    private static Integer toInt(Object value) {
        return value == null ? null : Integer.valueOf(value);
    }
}
