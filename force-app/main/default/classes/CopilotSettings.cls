/** Runtime settings from Copilot_Setting__mdt.Default, with safe fallbacks. */
public with sharing class CopilotSettings {
    public String model = 'claude-opus-5-5';
    public String effort = 'low';
    public Integer maxTokens = 16000;
    public Boolean enableFallbacks = true;

    public static CopilotSettings load() {
        CopilotSettings s = new CopilotSettings();
        Copilot_Setting__mdt rec = Copilot_Setting__mdt.getInstance('Default');
        if (rec == null) {
            return s;
        }
        if (String.isNotBlank(rec.Model__c)) {
            s.model = rec.Model__c;
        }
        if (String.isNotBlank(rec.Effort__c)) {
            s.effort = rec.Effort__c;
        }
        if (rec.Max_Tokens__c != null) {
            s.maxTokens = rec.Max_Tokens__c.intValue();
        }
        s.enableFallbacks = rec.Enable_Fallbacks__c;
        return s;
    }
}
