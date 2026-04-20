@RestResource(urlMapping='/agentforce360/v1/prompt')
global with sharing class Agentforce360IframeApi {
    global class ApiEnvelope {
        public Boolean success;
        public String message;
        public Agentforce360Orchestrator.PromptResponse data;
    }

    @HttpPost
    global static ApiEnvelope postPrompt() {
        ApiEnvelope envelope = new ApiEnvelope();
        envelope.success = false;
        envelope.message = 'Unhandled error';

        try {
            String rawBody = RestContext.request.requestBody == null
                ? null
                : RestContext.request.requestBody.toString();
            if (String.isBlank(rawBody)) {
                throw new AuraHandledException('Request body is required');
            }

            Agentforce360Orchestrator.PromptRequest requestPayload =
                (Agentforce360Orchestrator.PromptRequest) JSON.deserialize(
                    rawBody,
                    Agentforce360Orchestrator.PromptRequest.class
                );

            Agentforce360Orchestrator.PromptResponse responseData =
                Agentforce360Orchestrator.processPrompt(requestPayload);

            envelope.success = responseData.success;
            envelope.message = responseData.success ? 'OK' : responseData.errorMessage;
            envelope.data = responseData;
            return envelope;
        } catch (Exception e) {
            RestContext.response.statusCode = 400;
            envelope.message = e.getMessage();
            return envelope;
        }
    }
}
