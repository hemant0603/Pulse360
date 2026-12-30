@IsTest
private class PaymentNotificationQueueableTest {

    @TestSetup
    static void setupData() {
        Gym__c gym = new Gym__c(Name = 'Test Gym');
        insert gym;

        Member__c member = new Member__c(
            Name = 'Test Member',
            Gym__c = gym.Id,
            Phone__c = '9876543210'
        );
        insert member;

        Membership_Plan__c plan = new Membership_Plan__c(
            Name = 'Monthly Plan',
            Price__c = 1000,
            Duration__c = 1,
            Plan_Type__c = 'Monthly'
        );
        insert plan;

        Enrollment__c enrollment = new Enrollment__c(
            Name = 'Test Enrollment',
            Member__c = member.Id,
            Membership_Plan__c = plan.Id,
            Start_Date__c = Date.today(),
            End_Date__c = Date.today().addMonths(1),
            Status__c = 'Cancelled'
        );
        insert enrollment;
    }

    @IsTest
    static void testNotificationSentOnPaidPayment() {
        Member__c member = [SELECT Id FROM Member__c LIMIT 1];
        Enrollment__c enrollment = [SELECT Id FROM Enrollment__c LIMIT 1];

        Payment__c payment = new Payment__c(
            Name = 'Paid Payment',
            Member__c = member.Id,
            Enrollment__c = enrollment.Id,
            Amount__c = 1000,
            Payment_Status__c = 'Paid'
        );

        Test.setMock(HttpCalloutMock.class, new PaymentCalloutMock(200));

        Test.startTest();
        insert payment;
        Test.stopTest();

        Payment__c savedPayment = [
            SELECT Notification_Status__c
            FROM Payment__c
            WHERE Id = :payment.Id
        ];

        Assert.areEqual('Sent', savedPayment.Notification_Status__c,
            'Notification status should be Sent when the server returns a success response.');
    }

    @IsTest
    static void testNotificationFailedWhenServerReturnsError() {
        Member__c member = [SELECT Id FROM Member__c LIMIT 1];
        Enrollment__c enrollment = [SELECT Id FROM Enrollment__c LIMIT 1];

        Payment__c payment = new Payment__c(
            Name = 'Paid Payment',
            Member__c = member.Id,
            Enrollment__c = enrollment.Id,
            Amount__c = 1000,
            Payment_Status__c = 'Paid'
        );

        Test.setMock(HttpCalloutMock.class, new PaymentCalloutMock(500));

        Test.startTest();
        insert payment;
        Test.stopTest();

        Payment__c savedPayment = [
            SELECT Notification_Status__c
            FROM Payment__c
            WHERE Id = :payment.Id
        ];
        Assert.areEqual('Failed', savedPayment.Notification_Status__c,
            'Notification status should be Failed when the server returns an error response.');

        Enrollment__c savedEnrollment = [
            SELECT Status__c
            FROM Enrollment__c
            WHERE Id = :enrollment.Id
        ];
        Assert.areEqual('Active', savedEnrollment.Status__c,
            'Enrollment should still become Active even if the notification fails.');
    }

    @IsTest
    static void testNoNotificationForPendingPayment() {
        Member__c member = [SELECT Id FROM Member__c LIMIT 1];
        Enrollment__c enrollment = [SELECT Id FROM Enrollment__c LIMIT 1];

        Payment__c payment = new Payment__c(
            Name = 'Pending Payment',
            Member__c = member.Id,
            Enrollment__c = enrollment.Id,
            Amount__c = 1000,
            Payment_Status__c = 'Pending'
        );

        Test.setMock(HttpCalloutMock.class, new PaymentCalloutMock(200));

        Test.startTest();
        insert payment;
        Test.stopTest();

        Payment__c savedPayment = [
            SELECT Notification_Status__c
            FROM Payment__c
            WHERE Id = :payment.Id
        ];

        Assert.isNull(savedPayment.Notification_Status__c,
            'No notification should be sent for a Pending payment.');
    }

    @IsTest
    static void testNoNotificationIfStatusChangesBeforeJobRuns() {
        Member__c member = [SELECT Id FROM Member__c LIMIT 1];
        Enrollment__c enrollment = [SELECT Id FROM Enrollment__c LIMIT 1];

        Payment__c payment = new Payment__c(
            Name = 'Paid Payment',
            Member__c = member.Id,
            Enrollment__c = enrollment.Id,
            Amount__c = 1000,
            Payment_Status__c = 'Paid'
        );

        Test.setMock(HttpCalloutMock.class, new PaymentCalloutMock(200));

        Test.startTest();
        insert payment;

        Payment__c paymentToUpdate = new Payment__c();
        paymentToUpdate.Id = payment.Id;
        paymentToUpdate.Payment_Status__c = 'Failed';
        update paymentToUpdate;
        Test.stopTest();

        Payment__c savedPayment = [
            SELECT Notification_Status__c
            FROM Payment__c
            WHERE Id = :payment.Id
        ];

        Assert.isNull(savedPayment.Notification_Status__c,
            'No notification should be sent if the payment is no longer Paid when the job runs.');
    }
}