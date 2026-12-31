package com.mohanpednekar.puzzall;

import java.util.HashSet;
import java.util.Set;

/** Bounded validation before Android's deliberately lenient org.json parser.
 * Rejects ambiguous keys, trailing values and non-JSON syntax; typed board
 * validation remains the responsibility of NumericPracticeWire. */
final class StrictJson {
    private static final int MAX_LENGTH = 65536;
    private static final int MAX_DEPTH = 32;
    private final String raw;
    private int pos;
    private StrictJson(String raw) { this.raw = raw; }

    static void requireObject(String raw) {
        if (raw == null || raw.isEmpty() || raw.length() > MAX_LENGTH) throw invalid();
        StrictJson parser = new StrictJson(raw);
        parser.space();
        parser.object(1);
        parser.space();
        if (parser.pos != raw.length()) throw invalid();
    }
    private static IllegalArgumentException invalid() {
        return new IllegalArgumentException("Malformed or ambiguous JSON");
    }
    private void space() {
        while (pos < raw.length()) {
            char c = raw.charAt(pos);
            if (c != ' ' && c != '\t' && c != '\r' && c != '\n') break;
            pos++;
        }
    }
    private boolean take(char expected) {
        if (pos < raw.length() && raw.charAt(pos) == expected) { pos++; return true; }
        return false;
    }
    private void need(char expected) { if (!take(expected)) throw invalid(); }
    private void object(int depth) {
        if (depth > MAX_DEPTH) throw invalid();
        need('{'); space();
        if (take('}')) return;
        Set<String> keys = new HashSet<>();
        do {
            space();
            if (!keys.add(string())) throw invalid();
            space(); need(':'); value(depth); space();
        } while (take(','));
        need('}');
    }
    private void array(int depth) {
        if (depth > MAX_DEPTH) throw invalid();
        need('['); space();
        if (take(']')) return;
        do { value(depth); space(); } while (take(','));
        need(']');
    }
    private void value(int depth) {
        space();
        if (pos == raw.length()) throw invalid();
        switch (raw.charAt(pos)) {
            case '{': object(depth + 1); return;
            case '[': array(depth + 1); return;
            case '"': string(); return;
            case 't': literal("true"); return;
            case 'f': literal("false"); return;
            case 'n': literal("null"); return;
            default: number();
        }
    }
    private void literal(String expected) {
        if (!raw.startsWith(expected, pos)) throw invalid();
        pos += expected.length();
    }
    private static boolean digit(char c) { return c >= '0' && c <= '9'; }
    private boolean digit() { return pos < raw.length() && digit(raw.charAt(pos)); }
    private void digits() {
        if (!digit()) throw invalid();
        while (digit()) pos++;
    }
    private void number() {
        take('-');
        if (!take('0')) digits();
        if (take('.')) digits();
        if (take('e') || take('E')) {
            if (!take('+')) take('-');
            digits();
        }
    }
    private String string() {
        need('"');
        StringBuilder value = new StringBuilder();
        while (pos < raw.length()) {
            char c = raw.charAt(pos++);
            if (c == '"') return value.toString();
            if (c < 0x20) throw invalid();
            if (c != '\\') { value.append(c); continue; }
            if (pos == raw.length()) throw invalid();
            switch (raw.charAt(pos++)) {
                case '"': value.append('"'); break;
                case '\\': value.append('\\'); break;
                case '/': value.append('/'); break;
                case 'b': value.append('\b'); break;
                case 'f': value.append('\f'); break;
                case 'n': value.append('\n'); break;
                case 'r': value.append('\r'); break;
                case 't': value.append('\t'); break;
                case 'u':
                    int unit = 0;
                    for (int i = 0; i < 4; i++) {
                        if (pos == raw.length()) throw invalid();
                        char hex = raw.charAt(pos++);
                        int d = hex >= '0' && hex <= '9' ? hex - '0' :
                                hex >= 'a' && hex <= 'f' ? hex - 'a' + 10 :
                                hex >= 'A' && hex <= 'F' ? hex - 'A' + 10 : -1;
                        if (d < 0) throw invalid();
                        unit = unit * 16 + d;
                    }
                    value.append((char) unit); break;
                default: throw invalid();
            }
        }
        throw invalid();
    }
}
