@IsTest
private class PiiMaskerTest {
    @IsTest
    static void masksEmail() {
        PiiMasker.Result r = PiiMasker.mask('Reach me at jane.doe+help@example.co.uk please');
        Assert.areEqual('Reach me at [EMAIL] please', r.text);
        Assert.areEqual(1, r.redactions);
    }

    @IsTest
    static void masksPhoneFormats() {
        PiiMasker.Result r = PiiMasker.mask('Call +1 415-555-0132 or (415) 555 0199');
        Assert.areEqual('Call [PHONE] or [PHONE]', r.text);
        Assert.areEqual(2, r.redactions);
    }

    @IsTest
    static void masksCardBeforePhone() {
        PiiMasker.Result r = PiiMasker.mask('Card 4111 1111 1111 1111 was charged twice');
        Assert.areEqual('Card [CARD] was charged twice', r.text);
    }

    @IsTest
    static void masksSsn() {
        Assert.areEqual('SSN [SSN].', PiiMasker.mask('SSN 123-45-6789.').text);
    }

    @IsTest
    static void leavesCleanTextAndHandlesNull() {
        PiiMasker.Result clean = PiiMasker.mask('Order 12345 is late');
        Assert.areEqual('Order 12345 is late', clean.text);
        Assert.areEqual(0, clean.redactions);
        Assert.areEqual('', PiiMasker.mask(null).text);
    }
}
