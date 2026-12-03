import { createElement } from 'lwc';
import CaseCopilot from 'c/caseCopilot';
import summarizeCase from '@salesforce/apex/CopilotController.summarizeCase';
import draftReply from '@salesforce/apex/CopilotController.draftReply';
import suggestActions from '@salesforce/apex/CopilotController.suggestActions';
import executeAction from '@salesforce/apex/CopilotController.executeAction';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';

jest.mock('@salesforce/apex/CopilotController.summarizeCase', () => ({ default: jest.fn() }), { virtual: true });
jest.mock('@salesforce/apex/CopilotController.draftReply', () => ({ default: jest.fn() }), { virtual: true });
jest.mock('@salesforce/apex/CopilotController.suggestActions', () => ({ default: jest.fn() }), { virtual: true });
jest.mock('@salesforce/apex/CopilotController.executeAction', () => ({ default: jest.fn() }), { virtual: true });
jest.mock('lightning/uiRecordApi', () => ({ notifyRecordUpdateAvailable: jest.fn(() => Promise.resolve()) }), {
    virtual: true
});

const CASE_ID = '500000000000001AAA';
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function mount() {
    const el = createElement('c-case-copilot', { is: CaseCopilot });
    el.recordId = CASE_ID;
    document.body.appendChild(el);
    return el;
}

const $ = (el, id) => el.shadowRoot.querySelector(`[data-id="${id}"]`);
const $$ = (el, id) => el.shadowRoot.querySelectorAll(`[data-id="${id}"]`);

describe('c-case-copilot', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('shows the empty state before any request', () => {
        const el = mount();
        expect($(el, 'empty')).not.toBeNull();
        expect($(el, 'result')).toBeNull();
    });

    it('renders a summary returned by Apex', async () => {
        summarizeCase.mockResolvedValue({ success: true, text: '- Login fails', actions: [] });
        const el = mount();
        $(el, 'summarize').click();
        await flush();
        expect(summarizeCase).toHaveBeenCalledWith({ caseId: CASE_ID });
        expect($(el, 'result').value).toBe('- Login fails');
        expect($(el, 'empty')).toBeNull();
    });

    it('shows a server-side failure message', async () => {
        draftReply.mockResolvedValue({ success: false, errorMessage: 'Claude API rate limit reached.' });
        const el = mount();
        $(el, 'reply').click();
        await flush();
        expect($(el, 'error').textContent).toBe('Claude API rate limit reached.');
    });

    it('shows a friendly message when the Apex call throws', async () => {
        summarizeCase.mockRejectedValue({ body: { message: 'Insufficient access' } });
        const el = mount();
        $(el, 'summarize').click();
        await flush();
        expect($(el, 'error').textContent).toBe('Insufficient access');
    });

    it('lists suggested actions and executes one only after confirmation', async () => {
        suggestActions.mockResolvedValue({
            success: true,
            text: 'Recommended:',
            actions: [
                {
                    name: 'update_priority',
                    label: 'Set priority to High',
                    rationale: 'VIP',
                    inputJson: '{"priority":"High"}'
                },
                { name: 'escalate', label: 'Escalate case', rationale: 'Outage', inputJson: '{"reason":"Outage"}' }
            ]
        });
        executeAction.mockResolvedValue({ success: true, text: 'Done: Set priority to High' });
        const el = mount();
        $(el, 'actions').click();
        await flush();

        expect($$(el, 'confirm')).toHaveLength(2);
        expect(executeAction).not.toHaveBeenCalled();

        $$(el, 'confirm')[0].click();
        await flush();
        expect(executeAction).toHaveBeenCalledWith({
            caseId: CASE_ID,
            actionName: 'update_priority',
            inputJson: '{"priority":"High"}'
        });
        expect(notifyRecordUpdateAvailable).toHaveBeenCalledWith([{ recordId: CASE_ID }]);
        expect($$(el, 'confirm')).toHaveLength(1);
    });

    it('dismisses an action without calling Apex', async () => {
        suggestActions.mockResolvedValue({
            success: true,
            text: 'One idea',
            actions: [{ name: 'escalate', label: 'Escalate case', rationale: 'r', inputJson: '{}' }]
        });
        const el = mount();
        $(el, 'actions').click();
        await flush();
        $(el, 'dismiss').click();
        await flush();
        expect($$(el, 'confirm')).toHaveLength(0);
        expect(executeAction).not.toHaveBeenCalled();
    });
});
