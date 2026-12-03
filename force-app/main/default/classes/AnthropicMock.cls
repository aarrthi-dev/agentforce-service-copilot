/** HttpCalloutMock that replays queued responses in order (last one repeats) and records requests. */
@IsTest
public class AnthropicMock implements HttpCalloutMock {
    public List<HttpResponse> responses = new List<HttpResponse>();
    public List<HttpRequest> requests = new List<HttpRequest>();
    public Boolean throwTimeout = false;

    public AnthropicMock add(Integer status, String body) {
        HttpResponse res = new HttpResponse();
        res.setStatusCode(status);
        res.setHeader('Content-Type', 'application/json');
        res.setBody(body);
        responses.add(res);
        return this;
    }

    public HttpResponse respond(HttpRequest req) {
        requests.add(req);
        if (throwTimeout) {
            throw new CalloutException('Read timed out');
        }
        return responses.size() > 1 ? responses.remove(0) : responses[0];
    }

    public static String messageBody(String stopReason, List<Object> content) {
        return JSON.serialize(
            new Map<String, Object>{
                'id' => 'msg_test',
                'type' => 'message',
                'role' => 'assistant',
                'model' => 'claude-opus-5-5',
                'stop_reason' => stopReason,
                'usage' => new Map<String, Object>{ 'input_tokens' => 1200, 'output_tokens' => 85 },
                'content' => content
            }
        );
    }

    public static String textBody(String text) {
        return messageBody(
            'end_turn',
            new List<Object>{
                new Map<String, Object>{ 'type' => 'thinking', 'thinking' => '', 'signature' => 'sig' },
                new Map<String, Object>{ 'type' => 'text', 'text' => text }
            }
        );
    }

    public static String errorBody(String type, String message) {
        return JSON.serialize(
            new Map<String, Object>{
                'type' => 'error',
                'error' => new Map<String, Object>{ 'type' => type, 'message' => message }
            }
        );
    }
}
