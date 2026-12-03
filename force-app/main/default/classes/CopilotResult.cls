/**
 * Returned to the LWC. Errors are returned (not thrown) so the audit row written in the same
 * transaction is not rolled back by an AuraHandledException.
 */
public with sharing class CopilotResult {
    @AuraEnabled
    public Boolean success = true;
    @AuraEnabled
    public String text;
    @AuraEnabled
    public List<SuggestedAction> actions = new List<SuggestedAction>();
    @AuraEnabled
    public String errorMessage;

    public static CopilotResult failure(String message) {
        CopilotResult r = new CopilotResult();
        r.success = false;
        r.errorMessage = message;
        return r;
    }

    public class SuggestedAction {
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String label;
        @AuraEnabled
        public String rationale;
        @AuraEnabled
        public String inputJson;
    }
}
