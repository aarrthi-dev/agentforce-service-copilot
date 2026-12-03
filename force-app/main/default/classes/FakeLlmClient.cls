/** In-memory LlmClient for service tests: returns a canned response or throws, and records the request. */
@IsTest
public class FakeLlmClient implements LlmClient {
    public LlmResponse response;
    public Exception failure;
    public LlmRequest lastRequest;
    public Integer calls = 0;

    public static FakeLlmClient returning(String text) {
        FakeLlmClient f = new FakeLlmClient();
        f.response = new LlmResponse();
        f.response.text = text;
        f.response.model = 'claude-opus-5-5';
        f.response.inputTokens = 900;
        f.response.outputTokens = 120;
        f.response.latencyMs = 1500;
        return f;
    }

    public FakeLlmClient withToolCall(String name, Map<String, Object> input) {
        response.toolCalls.add(new LlmResponse.ToolCall('toolu_' + response.toolCalls.size(), name, input));
        return this;
    }

    public LlmResponse send(LlmRequest request) {
        calls++;
        lastRequest = request;
        if (failure != null) {
            throw failure;
        }
        return response;
    }
}
