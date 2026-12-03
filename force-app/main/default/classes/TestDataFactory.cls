@IsTest
public class TestDataFactory {
    public static Case createCase(String description, Integer commentCount) {
        Account acct = new Account(Name = 'Acme Corp');
        insert acct;
        Case c = new Case(
            Subject = 'Cannot log in after password reset',
            Description = description,
            Status = 'New',
            Priority = 'Medium',
            Origin = 'Email',
            AccountId = acct.Id
        );
        insert c;
        List<CaseComment> comments = new List<CaseComment>();
        for (Integer i = 0; i < commentCount; i++) {
            comments.add(new CaseComment(ParentId = c.Id, CommentBody = 'Follow-up note ' + i, IsPublished = false));
        }
        insert comments;
        return c;
    }

    public static User createUser(String profileName) {
        Profile p = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
        String unique = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
        User u = new User(
            Alias = 'cop' + unique.left(5),
            Email = 'copilot.test' + unique + '@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Tester',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'copilot.test' + unique + '@example.com.copilot'
        );
        insert u;
        return u;
    }
}
