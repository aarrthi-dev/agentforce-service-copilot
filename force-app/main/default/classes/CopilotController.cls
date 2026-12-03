/** Thin @AuraEnabled facade for the caseCopilot LWC. Not cacheable: every call does a callout or DML. */
public with sharing class CopilotController {
    @TestVisible
    static LlmClient clientOverride;

    private static CaseCopilotService service() {
        return new CaseCopilotService(clientOverride != null ? clientOverride : new AnthropicClient());
    }

    @AuraEnabled
    public static CopilotResult summarizeCase(Id caseId) {
        return service().summarize(caseId);
    }

    @AuraEnabled
    public static CopilotResult draftReply(Id caseId) {
        return service().draftReply(caseId);
    }

    @AuraEnabled
    public static CopilotResult suggestActions(Id caseId) {
        return service().suggestActions(caseId);
    }

    @AuraEnabled
    public static CopilotResult executeAction(Id caseId, String actionName, String inputJson) {
        return service().executeAction(caseId, actionName, inputJson);
    }
}
