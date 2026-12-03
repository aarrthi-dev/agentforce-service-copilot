public with sharing class LlmRequest {
    public String systemPrompt;
    /** Messages API shape: [{ "role": "user", "content": "..." }] */
    public List<Map<String, Object>> messages = new List<Map<String, Object>>();
    /** Optional tool definitions (Messages API `tools`). */
    public List<Map<String, Object>> tools;
    /** Overrides the configured max tokens when set. */
    public Integer maxTokens;

    public LlmRequest(String systemPrompt, String userContent) {
        this.systemPrompt = systemPrompt;
        this.messages.add(new Map<String, Object>{ 'role' => 'user', 'content' => userContent });
    }
}
