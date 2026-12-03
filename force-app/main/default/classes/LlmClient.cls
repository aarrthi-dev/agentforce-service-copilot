/**
 * Seam between Copilot logic and the model provider. Production uses AnthropicClient;
 * tests and future providers plug in their own implementation.
 */
public interface LlmClient {
    LlmResponse send(LlmRequest request);
}
