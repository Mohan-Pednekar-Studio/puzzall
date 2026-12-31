package com.mohanpednekar.puzzall;

import java.util.Locale;

/** Only the exact neutral V2 routes supported by this local consumer. */
enum NumericPracticeFamily {
    MAGIC("magicSquare","PUZZALL-MAGIC/1","puzzall-magic-practice-v1",256),
    SUDOKU("sudoku","PUZZALL-SUDOKU/1","puzzall-sudoku-practice-v1",320),
    KNIGHT("knightsTour","PUZZALL-KNIGHT/1","puzzall-knight-practice-v1",320);
    final String wireName,recordHeader,fileName;
    final int maxBytes;
    NumericPracticeFamily(String wireName,String recordHeader,String fileName,int maxBytes) {
        this.wireName=wireName;this.recordHeader=recordHeader;this.fileName=fileName;this.maxBytes=maxBytes;
    }
    boolean supports(String band) {
        return "beginner".equals(band)||"easy".equals(band)||(this==SUDOKU&&"medium".equals(band))||
            (this==KNIGHT&&("medium".equals(band)||"hard".equals(band)));
    }
    boolean validCount(int count) { return this==SUDOKU?count==81:this==KNIGHT?count==25||count==36:count==9||count==16||count==25; }
    int maxSymbol(int count) { return this==SUDOKU?9:count; }
    String displayName(Locale locale) {
        return this==MAGIC?"Magic Square":this==KNIGHT?"Knight\'s Tour":locale!=null&&"JP".equalsIgnoreCase(locale.getCountry())?"Number Place":"Sudoku";
    }
}
