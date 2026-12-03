import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import summarizeCase from '@salesforce/apex/CopilotController.summarizeCase';
import draftReply from '@salesforce/apex/CopilotController.draftReply';
import suggestActions from '@salesforce/apex/CopilotController.suggestActions';
import executeAction from '@salesforce/apex/CopilotController.executeAction';

const MODES = {
    summary: { call: summarizeCase, title: 'Case summary' },
    reply: { call: draftReply, title: 'Draft reply' },
    actions: { call: suggestActions, title: 'Suggested next actions' }
};

export default class CaseCopilot extends LightningElement {
    @api recordId;

    isLoading = false;
    resultTitle;
    resultText;
    actions = [];
    errorMessage;
    runningAction;

    get hasResult() {
        return !this.isLoading && !this.errorMessage && (Boolean(this.resultText) || this.actions.length > 0);
    }

    get isEmpty() {
        return !this.isLoading && !this.errorMessage && !this.hasResult;
    }

    get hasActions() {
        return this.actions.length > 0;
    }

    handleSummarize() {
        return this.run('summary');
    }

    handleDraftReply() {
        return this.run('reply');
    }

    handleSuggestActions() {
        return this.run('actions');
    }

    async run(modeName) {
        const mode = MODES[modeName];
        this.reset();
        this.isLoading = true;
        try {
            const result = await mode.call({ caseId: this.recordId });
            if (!result.success) {
                this.errorMessage = result.errorMessage;
                return;
            }
            this.resultTitle = mode.title;
            this.resultText = result.text;
            this.actions = (result.actions || []).map((a, i) => ({ ...a, key: `${a.name}-${i}` }));
        } catch (error) {
            this.errorMessage = reduceError(error);
        } finally {
            this.isLoading = false;
        }
    }

    async handleConfirmAction(event) {
        const key = event.currentTarget.dataset.key;
        const action = this.actions.find((a) => a.key === key);
        if (!action) {
            return;
        }
        this.runningAction = key;
        try {
            const result = await executeAction({
                caseId: this.recordId,
                actionName: action.name,
                inputJson: action.inputJson
            });
            if (result.success) {
                this.actions = this.actions.filter((a) => a.key !== key);
                this.toast('success', result.text);
                await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            } else {
                this.toast('error', result.errorMessage);
            }
        } catch (error) {
            this.toast('error', reduceError(error));
        } finally {
            this.runningAction = undefined;
        }
    }

    handleDismissAction(event) {
        const key = event.currentTarget.dataset.key;
        this.actions = this.actions.filter((a) => a.key !== key);
    }

    reset() {
        this.resultTitle = undefined;
        this.resultText = undefined;
        this.actions = [];
        this.errorMessage = undefined;
    }

    toast(variant, message) {
        this.dispatchEvent(
            new ShowToastEvent({ title: variant === 'success' ? 'Done' : 'Copilot error', message, variant })
        );
    }
}

function reduceError(error) {
    return error?.body?.message || error?.message || 'Something went wrong. Please try again.';
}
