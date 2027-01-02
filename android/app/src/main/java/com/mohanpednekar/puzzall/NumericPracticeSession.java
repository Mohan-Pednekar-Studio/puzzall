package com.mohanpednekar.puzzall;

import java.util.Arrays;

/** Immutable accepted input state; only the shared engine evaluates entries. */
final class NumericPracticeSession {
    final NumericPracticeWire.Board board;
    private final NumericPracticeWire wire;
    private final NumericPracticeWire.Board root;
    private final Integer[] entries;
    private NumericPracticeSession(NumericPracticeWire wire,NumericPracticeWire.Board root,NumericPracticeWire.Board board,Integer[] entries) {
        this.wire=wire;this.root=root;this.board=board;this.entries=entries.clone();
    }
    Integer[] entries() { return entries.clone(); }
    static NumericPracticeSession generate(NumericPracticeWire wire,String band,String rootSeed) throws Exception {
        NumericPracticeWire.Board initial=wire.generate(band,rootSeed);
        NumericPracticeWire.Board replay=wire.evaluate(band,initial.seed,initial.givens());
        if(!initial.sameVisibleState(replay)) throw new IllegalStateException("Initial board did not replay");
        return new NumericPracticeSession(wire,initial,replay,initial.givens());
    }
    static NumericPracticeSession reopen(NumericPracticeWire wire,String band,String acceptedSeed,Integer[] entries) throws Exception {
        NumericPracticeSession initial=generate(wire,band,acceptedSeed);
        if(!initial.board.seed.equals(acceptedSeed)) throw new IllegalArgumentException("Saved seed changed");
        return initial.replace(entries);
    }
    NumericPracticeSession edit(int index,Integer value) throws Exception {
        if(board.solved||index<0||index>=entries.length||root.givens()[index]!=null)
            throw new IllegalArgumentException("Locked or unavailable entry");
        Integer[] next=entries.clone();next[index]=value;return replace(next);
    }
    NumericPracticeSession restart() throws Exception { return replace(root.givens()); }
    NumericPracticeSession replaceCageEntries(Integer[] next)throws Exception {
        if(board.family!=NumericPracticeFamily.CAGE_MATH)throw new IllegalArgumentException("Wrong Check family");
        return replace(next);
    }
    private NumericPracticeSession replace(Integer[] next) throws Exception {
        if(next==null||next.length!=entries.length) throw new IllegalArgumentException("Wrong entry count");
        next=next.clone();Integer[] givens=root.givens();
        for(int i=0;i<next.length;i++) {
            if(givens[i]!=null&&!givens[i].equals(next[i])) throw new IllegalArgumentException("Saved entry changed a given");
            if(next[i]!=null&&!NumericPracticeWire.contains(root.symbols(),next[i])) throw new IllegalArgumentException("Unknown symbol");
        }
        NumericPracticeWire.Board accepted=wire.evaluate(board.band,board.seed,next);
        root.requireSamePuzzle(accepted);return new NumericPracticeSession(wire,root,accepted,next);
    }
    boolean sameInput(NumericPracticeSession other) {
        return other!=null&&board.sameVisibleState(other.board)&&Arrays.equals(entries,other.entries);
    }
}
