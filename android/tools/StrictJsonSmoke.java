package com.mohanpednekar.puzzall;

/** Standalone host-Java syntax checks, no Android or alternate puzzle engine. */
public final class StrictJsonSmoke {
    private static void reject(String raw) {
        try { StrictJson.requireObject(raw); }
        catch (IllegalArgumentException expected) { return; }
        throw new AssertionError("Ambiguous JSON accepted: " + raw.substring(0, Math.min(80, raw.length())));
    }
    public static void main(String[] args) {
        for (String valid : new String[]{"{}", " {\"root\":[null,true,false,{},[],1,-3,0,0.5,-1e+2]}\n", "{\"a\":\"\\\"\\\\\\n\\u00e9\",\"b\":{\"a\":0}}"}) {
            StrictJson.requireObject(valid);
        }
        for (String invalid : new String[]{"{}{}", "{a:1}", "{'a':1}", "{\"a\":1,}", "{\"a\":[1,]}",
                "{\"a\":1,\"a\":2}", "{\"a\":{\"b\":0,\"\\u0062\":1}}", "{\"a\":/* comment */1}",
                "{\"a\":01}", "{\"a\":+1}", "{\"a\":.1}", "{\"a\":1.}", "{\"a\":1e}", "{\"a\":NaN}",
                "{\"a\":\"\\x00\"}", "{\"a\":\"\\u12ZZ\"}", "{\"a\":\"\n\"}", "[]", "{", "{}\u00a0", "{\"a\":\"" + "x".repeat(65536) + "\"}",
                "{\"a\":" + "[".repeat(33) + "0" + "]".repeat(33) + "}"}) {
            reject(invalid);
        }
        System.out.println("StrictJsonSmoke passed (3 valid and 22 invalid syntax/ambiguity cases)");
    }
}
