public with sharing class PaymentNotificationQueueable implements Queueable, Database.AllowsCallouts {

    private List<Id> paymentIds;

    public PaymentNotificationQueueable(List<Id> paymentIds) {
        this.paymentIds = paymentIds;
    }

    public void execute(QueueableContext context) {
 
        List<Payment__c> payments = [
            SELECT Id, Amount__c,
                   Member__r.Name, Member__r.Phone__c,
                   Enrollment__r.End_Date__c,
                   Enrollment__r.Membership_Plan__r.Name
            FROM Payment__c
            WHERE Id IN :paymentIds
            AND Payment_Status__c = 'Paid'
        ];

        if (payments.isEmpty()) {
            return;
        }

        
     List<Object> paymentList = new List<Object>();

        for (Payment__c p : payments) {
 hai
            Date endDate = null;
            String planName = null;

            if (p.Enrollment__r != null) {
                endDate = p.Enrollment__r.End_Date__c;
                planName = p.Enrollment__r.Membership_Plan__r.Name;
            }

            Map<String, Object> item = new Map<String, Object>();
            item.put('paymentId', p.Id);
            item.put('memberName', p.Member__r.Name);
            item.put('phone', p.Member__r.Phone__c);
            item.put('amount', p.Amount__c);
            item.put('plan', planName);
            item.put('enrollmentEndDate', endDate);

            paymentList.add(item);
        }

        Map<String, Object> body = new Map<String, Object>();
        body.put('event', 'payment_paid');
        body.put('payments', paymentList);

      
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Notification_API');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(body));
        req.setTimeout(20000);

        String status;

        try {
            HttpResponse res = new Http().send(req);

            if (res.getStatusCode() >= 200 && res.getStatusCode() < 300) {
                status = 'Sent';
            } else {
                status = 'Failed';
            }
        } catch (CalloutException e) {
         
            System.debug('Notification callout failed: ' + e.getMessage());
            status = 'Failed';
        }

         List<Payment__c> paymentsToUpdate = new List<Payment__c>();

        for (Payment__c p : payments) {
            Payment__c updatedPayment = new Payment__c();
            updatedPayment.Id = p.Id;
            updatedPayment.Notification_Status__c = status;
            paymentsToUpdate.add(updatedPayment);
        }

        update paymentsToUpdate;
    }
}