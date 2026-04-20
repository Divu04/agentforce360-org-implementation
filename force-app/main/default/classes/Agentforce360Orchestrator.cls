public with sharing class Agentforce360Orchestrator {
    public class PromptRequest {
        @AuraEnabled public String promptText;
        @AuraEnabled public String userId;
        @AuraEnabled public String sessionId;
        @AuraEnabled public String orgHost;
        @AuraEnabled public String pipelineEndpoint;
        @AuraEnabled public String iframeOrigin;
    }

    public class PromptResponse {
        @AuraEnabled public Boolean success;
        @AuraEnabled public String classification;
        @AuraEnabled public String markdownResponse;
        @AuraEnabled public String errorMessage;
    }

    @AuraEnabled
    public static PromptResponse processPrompt(PromptRequest requestPayload) {
        PromptResponse response = new PromptResponse();
        response.success = false;

        try {
            validateRequest(requestPayload);
            validateIframeIssuer(requestPayload.orgHost, requestPayload.iframeOrigin);

            String classification = classifyPrompt(requestPayload.promptText);
            String wrappedPrompt = buildPromptTemplate(classification, requestPayload.promptText);
            String markdown = callPipelineApi(
                wrappedPrompt,
                requestPayload.pipelineEndpoint,
                requestPayload.userId,
                requestPayload.sessionId
            );

            response.success = true;
            response.classification = classification;
            response.markdownResponse = markdown;
            return response;
        } catch (Exception e) {
            response.errorMessage = e.getMessage();
            return response;
        }
    }

    private static void validateRequest(PromptRequest requestPayload) {
        if (requestPayload == null || String.isBlank(requestPayload.promptText)) {
            throw new AuraHandledException('promptText is required');
        }
        if (String.isBlank(requestPayload.userId)) {
            throw new AuraHandledException('userId is required');
        }
    }

    private static void validateIframeIssuer(String orgHost, String iframeOrigin) {
        // Manual intervention: move this allowlist to Custom Metadata for each environment.
        if (String.isBlank(orgHost) || String.isBlank(iframeOrigin)) {
            throw new AuraHandledException('orgHost and iframeOrigin are required');
        }
        if (!iframeOrigin.contains(orgHost)) {
            throw new AuraHandledException('Iframe issuer mismatch');
        }
    }

    private static String classifyPrompt(String promptText) {
        String normalized = promptText == null ? '' : promptText.toLowerCase();
        if (normalized.contains('dosage') || normalized.contains('drug')) {
            return 'PHARMA_QUERY';
        }
        if (normalized.contains('policy') || normalized.contains('compliance')) {
            return 'COMPLIANCE_QUERY';
        }
        return 'GENERAL_QUERY';
    }

    private static String buildPromptTemplate(String classification, String originalPrompt) {
        String guardrails = 'Answer only from approved enterprise data. Do not reveal secrets.';
        return 'Classification: ' + classification + '\n'
            + 'Guardrails: ' + guardrails + '\n'
            + 'User Prompt: ' + originalPrompt;
    }

    @TestVisible
    private static String callPipelineApi(
        String wrappedPrompt,
        String pipelineEndpoint,
        String userId,
        String sessionId
    ) {
        if (String.isBlank(pipelineEndpoint)) {
            // Safe fallback for initial org testing without external dependencies.
            return '### Agentforce360 Response\n\n' + wrappedPrompt;
        }

        HttpRequest req = new HttpRequest();
        req.setMethod('POST');
        req.setEndpoint(pipelineEndpoint);
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(10000);

        Map<String, Object> payload = new Map<String, Object>{
            'prompt' => wrappedPrompt,
            'userId' => userId,
            'sessionId' => sessionId
        };
        req.setBody(JSON.serialize(payload));

        HttpResponse res = new Http().send(req);
        if (res.getStatusCode() >= 300) {
            throw new AuraHandledException('Pipeline API call failed: ' + res.getStatus());
        }

        Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        Object markdown = responseBody.get('markdown');
        return markdown == null ? res.getBody() : String.valueOf(markdown);
    }
}
