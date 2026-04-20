@IsTest
private class Agentforce360OrchestratorTest {
    private class PipelineMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"markdown":"### Mocked markdown"}');
            return res;
        }
    }

    @IsTest
    static void processPrompt_worksWithFallbackMode() {
        Agentforce360Orchestrator.PromptRequest req = new Agentforce360Orchestrator.PromptRequest();
        req.promptText = 'Give dosage guidance for this drug';
        req.userId = '005TEST';
        req.sessionId = 'SESSION1';
        req.orgHost = 'my.salesforce.com';
        req.iframeOrigin = 'https://my.salesforce.com/embedded';

        Test.startTest();
        Agentforce360Orchestrator.PromptResponse res = Agentforce360Orchestrator.processPrompt(req);
        Test.stopTest();

        System.assertEquals(true, res.success);
        System.assertEquals('PHARMA_QUERY', res.classification);
        System.assert(res.markdownResponse.contains('Agentforce360 Response'));
    }

    @IsTest
    static void processPrompt_worksWithPipelineCallout() {
        Test.setMock(HttpCalloutMock.class, new PipelineMock());

        Agentforce360Orchestrator.PromptRequest req = new Agentforce360Orchestrator.PromptRequest();
        req.promptText = 'What is the compliance policy?';
        req.userId = '005TEST';
        req.sessionId = 'SESSION2';
        req.orgHost = 'my.salesforce.com';
        req.iframeOrigin = 'https://my.salesforce.com/embedded';
        req.pipelineEndpoint = 'https://example.org/pipeline';

        Test.startTest();
        Agentforce360Orchestrator.PromptResponse res = Agentforce360Orchestrator.processPrompt(req);
        Test.stopTest();

        System.assertEquals(true, res.success);
        System.assertEquals('COMPLIANCE_QUERY', res.classification);
        System.assertEquals('### Mocked markdown', res.markdownResponse);
    }

    @IsTest
    static void processPrompt_failsForIssuerMismatch() {
        Agentforce360Orchestrator.PromptRequest req = new Agentforce360Orchestrator.PromptRequest();
        req.promptText = 'hello';
        req.userId = '005TEST';
        req.sessionId = 'SESSION3';
        req.orgHost = 'my.salesforce.com';
        req.iframeOrigin = 'https://other.example.com';

        Agentforce360Orchestrator.PromptResponse res = Agentforce360Orchestrator.processPrompt(req);
        System.assertEquals(false, res.success);
        System.assert(String.isNotBlank(res.errorMessage));
    }
}
