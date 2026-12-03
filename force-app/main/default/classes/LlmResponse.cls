public with sharing class LlmResponse {
    public String text = '';
    public List<ToolCall> toolCalls = new List<ToolCall>();
    public String model;
    public String stopReason;
    public Integer inputTokens;
    public Integer outputTokens;
    public Long latencyMs;

    public class ToolCall {
        public String id;
        public String name;
        public Map<String, Object> input;
        public ToolCall(String id, String name, Map<String, Object> input) {
            this.id = id;
            this.name = name;
            this.input = input == null ? new Map<String, Object>() : input;
        }
    }
}
