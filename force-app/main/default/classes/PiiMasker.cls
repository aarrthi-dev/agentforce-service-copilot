/**
 * The "trust layer": masks common PII patterns before any text leaves Salesforce.
 * Regex masking is best-effort (names and free-form addresses are NOT detected) - see README.
 */
public with sharing class PiiMasker {
    public class Result {
        public String text;
        public Integer redactions = 0;
    }

    // Order matters: specific patterns (email, SSN, card) run before the broader phone pattern.
    @TestVisible
    static final List<List<String>> RULES = new List<List<String>>{
        new List<String>{ '[EMAIL]', '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}' },
        new List<String>{ '[SSN]', '\\b\\d{3}-\\d{2}-\\d{4}\\b' },
        new List<String>{ '[CARD]', '\\b\\d(?:[ -]?\\d){12,18}\\b' },
        new List<String>{ '[PHONE]', '(?:\\+\\d{1,3}[ .-]?)?\\(?\\b\\d{3}\\)?[ .-]?\\d{3}[ .-]?\\d{4}\\b' }
    };

    public static Result mask(String input) {
        Result r = new Result();
        r.text = input == null ? '' : input;
        for (List<String> rule : RULES) {
            Matcher m = Pattern.compile(rule[1]).matcher(r.text);
            Integer hits = 0;
            while (m.find()) {
                hits++;
            }
            if (hits > 0) {
                r.text = r.text.replaceAll(rule[1], rule[0]);
                r.redactions += hits;
            }
        }
        return r;
    }
}
