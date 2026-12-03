@IsTest
private class CopilotControllerTest {
    @IsTest
    static void endToEndThroughHttpMock() {
        Case c = TestDataFactory.createCase('Printer on fire', 0);
        Test.setMock(HttpCalloutMock.class, new AnthropicMock().add(200, AnthropicMock.textBody('Done.')));
        Test.startTest();
        CopilotResult summary = CopilotController.summarizeCase(c.Id);
        Test.stopTest();
        Assert.isTrue(summary.success, summary.errorMessage);
        Assert.areEqual('Done.', summary.text);
    }

    @IsTest
    static void delegatesEveryAction() {
        Case c = TestDataFactory.createCase('desc', 0);
        CopilotController.clientOverride = FakeLlmClient.returning('ok');
        Assert.isTrue(CopilotController.draftReply(c.Id).success);
        Assert.isTrue(CopilotController.suggestActions(c.Id).success);
        Assert.isTrue(CopilotController.executeAction(c.Id, 'update_priority', '{"priority":"Low"}').success);
        Assert.areEqual(3, [SELECT COUNT() FROM Copilot_Interaction__c]);
    }
}
