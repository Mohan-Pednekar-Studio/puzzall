package com.mohanpednekar.puzzall;

import java.io.IOException;
import java.util.Arrays;

/** Off-UI-thread local persistence boundary. Never adopt an unverified
 * candidate. All instances share one process lock; no multi-process writer
 * is supported. No storage is opened/created here until the caller requests it.
 */
final class NumericPracticeStore {
    private static final Object PROCESS_LOCK = new Object();
    interface Backend {
        /** Null means confirmed absence, never unreadable/oversized data. */
        byte[] read() throws IOException;
        /** Write and finish atomically; throwing means outcome is uncertain. */
        void write(byte[] data) throws IOException;
    }
    enum Status { MISSING, MALFORMED, RESTORED }
    static final class Observation {
        final Status status;
        final NumericPracticeSession session;
        private final NumericPracticeStore owner;
        private final byte[] bytes;
        private boolean spent;
        private Observation(NumericPracticeStore owner, byte[] bytes, Status status, NumericPracticeSession session) {
            this.owner=owner; this.bytes=bytes==null?null:bytes.clone(); this.status=status; this.session=session;
        }
    }

    private final NumericPracticeWire wire;
    private final Backend backend;
    NumericPracticeStore(NumericPracticeWire wire, Backend backend) {
        if(wire==null||backend==null) throw new IllegalArgumentException("Missing practice boundary");
        this.wire=wire; this.backend=backend;
    }
    private byte[] readBounded() throws IOException {
        byte[] bytes=backend.read();
        if(bytes!=null&&bytes.length>wire.family.maxBytes)
            throw new IOException("Local numeric practice record exceeds bound");
        return bytes==null?null:bytes.clone();
    }

    Observation load() throws Exception {
        synchronized(PROCESS_LOCK) {
            NumericPracticeCapabilities.requireAvailable();
            byte[] data=readBounded();
            if(data==null) return new Observation(this,null,Status.MISSING,null);
            final NumericPracticeRecord record;
            try { record=NumericPracticeRecord.decode(wire.family,data); }
            catch(IllegalArgumentException malformed) {
                return new Observation(this,data,Status.MALFORMED,null);
            }
            // Engine refusal or unavailability is NOT evidence that the bytes
            // are structurally corrupt. No replacement observation is issued.
            NumericPracticeSession restored=record.restore(wire);
            return new Observation(this,data,Status.RESTORED,restored);
        }
    }

    /** Preview only, using the exact observed durable bytes. No write or spent observation. */
    String checkIdentity(Observation expected)throws Exception {
        synchronized(PROCESS_LOCK){
            if(expected==null||expected.owner!=this||expected.spent||expected.status!=Status.RESTORED||
                wire.family!=NumericPracticeFamily.CAGE_MATH||!Arrays.equals(expected.bytes,readBounded()))
                throw new IOException("Stale local Check observation");
            byte[] hash=java.security.MessageDigest.getInstance("SHA-256").digest(expected.bytes);
            StringBuilder identity=new StringBuilder(64);
            for(byte b:hash){identity.append(Character.forDigit((b&255)>>>4,16));identity.append(Character.forDigit(b&15,16));}
            return identity.toString();
        }
    }

    Observation commitProgress(Observation expected, NumericPracticeSession candidate) throws Exception {
        return commit(expected,candidate,Status.RESTORED,false);
    }
    /** Explicit new puzzle selection from a valid record, or first creation. */
    Observation startNew(Observation expected, NumericPracticeSession initial) throws Exception {
        if(expected==null) throw new IllegalArgumentException("Observed baseline required");
        if(expected.status==Status.MALFORMED) throw new IOException("Explicit malformed-record recovery required");
        return commit(expected,initial,expected.status,true);
    }
    /** An explicit caller decision may replace only the exact structurally
     * malformed snapshot seen in this store. Never automatic or used for
     * an unavailable engine or oversized/unreadable record. */
    Observation replaceMalformed(Observation expected, NumericPracticeSession initial) throws Exception {
        return commit(expected,initial,Status.MALFORMED,true);
    }

    private Observation commit(Observation expected,NumericPracticeSession candidate,Status required,boolean initialOnly) throws Exception {
        synchronized(PROCESS_LOCK) {
            if(expected==null||expected.owner!=this||expected.spent||expected.status!=required)
                throw new IOException("Unreconciled local numeric practice baseline");
            // After any attempted commit the old observation is unusable.
            // A failure (including after atomic rename) requires an exact reload.
            expected.spent=true;
            if(candidate==null||candidate.board.family!=wire.family)
                throw new IllegalArgumentException("Candidate route mismatch");
            NumericPracticeRecord next=NumericPracticeRecord.from(candidate);
            if(!initialOnly) {
                NumericPracticeRecord before=NumericPracticeRecord.from(expected.session);
                if(!before.band.equals(next.band)||!before.seed.equals(next.seed))
                    throw new IllegalArgumentException("Candidate changed puzzle identity");
            }
            NumericPracticeSession verified=initialOnly
                ? NumericPracticeSession.generate(wire,next.band,next.seed)
                : next.restore(wire);
            if(!next.equals(NumericPracticeRecord.from(verified)))
                throw new IllegalArgumentException("Candidate differs from accepted inputs or initial state");
            if(!candidate.sameInput(verified))
                throw new IllegalStateException("Candidate differs from authoritative replay");
            // Compare exact observed bytes, not just decoded identity/checksum.
            if(!Arrays.equals(expected.bytes,readBounded())) throw new IOException("Local numeric practice changed elsewhere");
            byte[] encoded=next.encode();
            backend.write(encoded.clone());
            if(!Arrays.equals(encoded,readBounded())) throw new IOException("Local numeric practice commit could not be verified");
            return new Observation(this,encoded,Status.RESTORED,verified);
        }
    }
}
