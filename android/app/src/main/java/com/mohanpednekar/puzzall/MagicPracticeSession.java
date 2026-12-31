package com.mohanpednekar.puzzall;

import java.util.Arrays;

/** Immutable accepted input state; only the shared engine evaluates entries. */
final class MagicPracticeSession {
    final MagicPracticeWire.Board board;
    private final MagicPracticeWire wire;
    private final MagicPracticeWire.Board root;
    private final Integer[] entries;
    private MagicPracticeSession(MagicPracticeWire wire,MagicPracticeWire.Board root,MagicPracticeWire.Board board,Integer[] entries) {
        this.wire=wire;this.root=root;this.board=board;this.entries=entries.clone();
    }
    Integer[] entries() { return entries.clone(); }
    static MagicPracticeSession generate(MagicPracticeWire wire,String band,String rootSeed) throws Exception {
        MagicPracticeWire.Board initial=wire.generate(band,rootSeed);
        MagicPracticeWire.Board replay=wire.evaluate(band,initial.seed,initial.givens());
        if(!initial.sameVisibleState(replay)) throw new IllegalStateException("Initial board did not replay");
        return new MagicPracticeSession(wire,initial,replay,initial.givens());
    }
    static MagicPracticeSession reopen(MagicPracticeWire wire,String band,String acceptedSeed,Integer[] entries) throws Exception {
        MagicPracticeSession initial=generate(wire,band,acceptedSeed);
        if(!initial.board.seed.equals(acceptedSeed)) throw new IllegalArgumentException("Saved seed changed");
        return initial.replace(entries);
    }
    MagicPracticeSession edit(int index,Integer value) throws Exception {
        if(board.solved||index<0||index>=entries.length||root.givens()[index]!=null)
            throw new IllegalArgumentException("Locked or unavailable entry");
        Integer[] next=entries.clone();next[index]=value;return replace(next);
    }
    MagicPracticeSession restart() throws Exception { return replace(root.givens()); }
    private MagicPracticeSession replace(Integer[] next) throws Exception {
        if(next==null||next.length!=entries.length) throw new IllegalArgumentException("Wrong entry count");
        next=next.clone();Integer[] givens=root.givens();
        for(int i=0;i<next.length;i++) {
            if(givens[i]!=null&&!givens[i].equals(next[i])) throw new IllegalArgumentException("Saved entry changed a given");
            if(next[i]!=null&&!MagicPracticeWire.contains(root.symbols(),next[i])) throw new IllegalArgumentException("Unknown symbol");
        }
        MagicPracticeWire.Board accepted=wire.evaluate(board.band,board.seed,next);
        root.requireSamePuzzle(accepted);return new MagicPracticeSession(wire,root,accepted,next);
    }
    boolean sameInput(MagicPracticeSession other) {
        return other!=null&&board.sameVisibleState(other.board)&&Arrays.equals(entries,other.entries);
    }
}
