/** Writes one Copilot_Interaction__c per model call or executed action. */
public with sharing class CopilotAuditLogger {
    public static void log(
        Id caseId,
        String action,
        LlmResponse response,
        Integer redactions,
        String maskedPrompt,
        String errorMessage
    ) {
        Copilot_Interaction__c rec = new Copilot_Interaction__c(
            Case__c = caseId,
            Action__c = action,
            Status__c = errorMessage == null ? 'Success' : 'Error',
            PII_Redactions__c = redactions,
            Error_Message__c = errorMessage == null ? null : errorMessage.left(255),
            // Store a hash, never the prompt itself: proves what was sent without keeping customer text.
            Prompt_Hash__c = maskedPrompt == null
                ? null
                : EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(maskedPrompt)))
        );
        if (response != null) {
            rec.Model__c = response.model;
            rec.Input_Tokens__c = response.inputTokens;
            rec.Output_Tokens__c = response.outputTokens;
            rec.Latency_Ms__c = response.latencyMs;
        }
        // System mode on purpose: the audit trail must be written even though users only get read access.
        Database.insert(rec, AccessLevel.SYSTEM_MODE);
    }
}
