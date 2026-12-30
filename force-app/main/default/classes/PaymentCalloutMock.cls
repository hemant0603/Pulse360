@IsTest
public class PaymentCalloutMock implements HttpCalloutMock {

    private Integer statusCode;

    public PaymentCalloutMock(Integer statusCode) {
        this.statusCode = statusCode;
    }

    public HttpResponse respond(HttpRequest req) {

        Assert.areEqual('POST', req.getMethod());
        Assert.areEqual('callout:Notification_API', req.getEndpoint());
        Assert.isTrue(req.getBody().contains('payment_paid'));

        HttpResponse res = new HttpResponse();

        res.setStatusCode(statusCode);
        res.setBody('{"message":"received"}');

        return res;
    }
}