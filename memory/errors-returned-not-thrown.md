---
name: errors-returned-not-thrown
description: Copilot errors are returned in CopilotResult so audit rows survive
type: project
---
`CaseCopilotService` catches exceptions and returns `CopilotResult.failure(...)` instead of throwing AuraHandledException.
**Why:** a thrown exception from an @AuraEnabled method rolls back the transaction, which would delete the
Error audit row - and failed calls are exactly the ones worth auditing.
**How to apply:** keep this pattern for any new @AuraEnabled method that writes audit data.
