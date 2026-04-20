@IsTest
private class Agentforce360IframeApiTest {
    @IsTest
    static void postPrompt_worksForValidRequest() {
        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/agentforce360/v1/prompt';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(
            '{"promptText":"drug dosage request","userId":"005TEST","sessionId":"S1","orgHost":"my.salesforce.com","iframeOrigin":"https://my.salesforce.com/bridge"}'
        );
        RestContext.request = req;
        RestContext.response = new RestResponse();

        Agentforce360IframeApi.ApiEnvelope response = Agentforce360IframeApi.postPrompt();

        System.assertEquals(true, response.success);
        System.assertNotEquals(null, response.data);
        System.assertEquals('PHARMA_QUERY', response.data.classification);
    }

    @IsTest
    static void postPrompt_returnsErrorForEmptyBody() {
        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/agentforce360/v1/prompt';
        req.httpMethod = 'POST';
        RestContext.request = req;
        RestContext.response = new RestResponse();

        Agentforce360IframeApi.ApiEnvelope response = Agentforce360IframeApi.postPrompt();

        System.assertEquals(false, response.success);
        System.assertEquals(400, RestContext.response.statusCode);
    }
}
