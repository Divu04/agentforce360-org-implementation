import { LightningElement, track } from 'lwc';
import processPrompt from '@salesforce/apex/Agentforce360Orchestrator.processPrompt';
import userId from '@salesforce/user/Id';

const IFRAME_ORIGIN = 'https://YOUR-IFRAME-DOMAIN.example.com';
const IFRAME_URL = `${IFRAME_ORIGIN}/agentforce-bridge`;
const PIPELINE_ENDPOINT = 'https://YOUR-PYTHON-API.example.com/api/v1/agent/ask';

export default class Agentforce360Console extends LightningElement {
    @track promptText = '';
    @track responseMarkdown = '';
    @track errorMessage = '';
    @track isBusy = false;
    @track iframeReady = false;

    get iframeUrl() {
        return IFRAME_URL;
    }

    connectedCallback() {
        window.addEventListener('message', this.handleIframeMessage);
    }

    disconnectedCallback() {
        window.removeEventListener('message', this.handleIframeMessage);
    }

    handlePromptChange(event) {
        this.promptText = event.target.value;
    }

    handleIframeLoad() {
        this.iframeReady = true;
    }

    handleIframeMessage = (event) => {
        if (event.origin !== IFRAME_ORIGIN || !event.data) {
            return;
        }

        if (event.data.type === 'AGENT_RESPONSE') {
            this.isBusy = false;
            this.errorMessage = event.data.errorMessage || '';
            this.responseMarkdown = event.data.markdownResponse || '';
        }
    };

    async handleSendViaIframe() {
        this.errorMessage = '';
        this.responseMarkdown = '';
        if (!this.promptText?.trim()) {
            this.errorMessage = 'Prompt is required.';
            return;
        }
        if (!this.iframeReady) {
            this.errorMessage = 'Iframe is not ready yet.';
            return;
        }

        const iframe = this.template.querySelector('iframe');
        this.isBusy = true;
        iframe.contentWindow.postMessage(
            {
                type: 'AGENT_REQUEST',
                promptText: this.promptText,
                userId,
                sessionId: Date.now().toString(),
                orgHost: window.location.hostname,
                iframeOrigin: IFRAME_ORIGIN,
                pipelineEndpoint: PIPELINE_ENDPOINT
            },
            IFRAME_ORIGIN
        );
    }

    async handleDirectApex() {
        this.errorMessage = '';
        this.responseMarkdown = '';
        if (!this.promptText?.trim()) {
            this.errorMessage = 'Prompt is required.';
            return;
        }

        this.isBusy = true;
        try {
            const result = await processPrompt({
                requestPayload: {
                    promptText: this.promptText,
                    userId,
                    sessionId: Date.now().toString(),
                    orgHost: window.location.hostname,
                    iframeOrigin: window.location.origin,
                    pipelineEndpoint: PIPELINE_ENDPOINT
                }
            });

            if (!result.success) {
                this.errorMessage = result.errorMessage || 'Unknown error from orchestrator.';
                return;
            }
            this.responseMarkdown = result.markdownResponse;
        } catch (error) {
            this.errorMessage = error?.body?.message || error?.message || 'Unexpected error.';
        } finally {
            this.isBusy = false;
        }
    }
}
