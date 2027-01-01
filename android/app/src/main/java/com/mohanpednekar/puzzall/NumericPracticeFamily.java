package com.mohanpednekar.puzzall;

import java.util.Locale;

/** Only the exact neutral V2 routes supported by this local consumer. */
enum NumericPracticeFamily {
    MAGIC("magicSquare","PUZZALL-MAGIC/1","puzzall-magic-practice-v1",256),
    SUDOKU("sudoku","PUZZALL-SUDOKU/1","puzzall-sudoku-practice-v1",320),
    KNIGHT("knightsTour","PUZZALL-KNIGHT/1","puzzall-knight-practice-v1",320),
    LATIN("latinSquare","PUZZALL-LATIN/1","puzzall-latin-practice-v1",320),
    BINARY("binaryPuzzle","PUZZALL-BINARY/1","puzzall-binary-practice-v1",512),
    FUTOSHIKI("futoshiki","PUZZALL-FUTOSHIKI/1","puzzall-futoshiki-practice-v1",320),
    SKYSCRAPERS("skyscrapers","PUZZALL-SKYSCRAPERS/1","puzzall-skyscrapers-practice-v1",320),
    DOTS("dots","PUZZALL-DOTS/1","puzzall-dots-practice-v1",320),
    JIGSAW_SUDOKU("jigsawSudoku","PUZZALL-JIGSAW-SUDOKU/1","puzzall-jigsaw-sudoku-practice-v1",320),
    SUM_CAGES("sumCages","PUZZALL-SUM-CAGES/1","puzzall-sum-cages-practice-v1",320),
    CAGE_MATH("cageMath","PUZZALL-CAGE-MATH/1","puzzall-cage-math-practice-v1",320),
    NONOGRAM("nonogram","PUZZALL-NONOGRAM/1","puzzall-nonogram-practice-v1",512),
    QUEENS("queens","PUZZALL-QUEENS/1","puzzall-queens-practice-v1",512),
    LIGHT_UP("lightUp","PUZZALL-LIGHT-UP/1","puzzall-light-up-practice-v1",512),
    LONE_NUMBERS("loneNumbers","PUZZALL-LONE-NUMBERS/1","puzzall-lone-numbers-practice-v1",512);
    final String wireName,recordHeader,fileName;
    final int maxBytes;
    NumericPracticeFamily(String wireName,String recordHeader,String fileName,int maxBytes) {
        this.wireName=wireName;this.recordHeader=recordHeader;this.fileName=fileName;this.maxBytes=maxBytes;
    }
    boolean usesMarkGrid(){return this==NONOGRAM||this==QUEENS||this==LIGHT_UP||this==LONE_NUMBERS;}
    boolean usesZero(){return this==BINARY||usesMarkGrid();}
    boolean supports(String band) {
        if(this==NONOGRAM)return "beginner".equals(band)||"easy".equals(band)||"medium".equals(band)||"hard".equals(band)||"expert".equals(band);
        if(this==QUEENS)return "beginner".equals(band)||"easy".equals(band)||"medium".equals(band);
        if(this==LIGHT_UP||this==LONE_NUMBERS)return "easy".equals(band)||"medium".equals(band);
        if(this==BINARY)return "beginner".equals(band)||"medium".equals(band);
        return "beginner".equals(band)||"easy".equals(band)||(this==SUDOKU&&"medium".equals(band))||
            (this==KNIGHT&&("medium".equals(band)||"hard".equals(band)));
    }
    boolean validCount(int count) {
        if(this==NONOGRAM)return count==25||count==64||count==100||count==144;
        if(this==QUEENS)return count==25||count==36||count==49||count==64||count==100;
        if(this==LIGHT_UP)return count==36||count==49||count==64||count==100||count==144;
        if(this==LONE_NUMBERS)return count==25||count==36||count==64||count==100; if(this==CAGE_MATH)return count==16||count==25||count==36;if(this==SUM_CAGES)return count==36||count==81;if(this==JIGSAW_SUDOKU)return count==36||count==49||count==64;if(this==DOTS)return count==16||count==25||count==36||count==49;if(this==SKYSCRAPERS)return count==16||count==36||count==49;if(this==FUTOSHIKI)return count==16||count==25||count==36||count==49;if(this==BINARY)return count==36||count==64||count==100||count==144;return this==SUDOKU?count==81:this==KNIGHT?count==25||count==36:this==LATIN?count==25||count==36||count==49||count==64:count==9||count==16||count==25; }
    boolean validCount(String band,int count) {
        if(usesMarkGrid())return supports(band)&&validCount(count);
        if(this==CAGE_MATH)return "beginner".equals(band)?count==16:"easy".equals(band)&&validCount(count);
        if(this==SUM_CAGES)return "beginner".equals(band)?count==36:"easy".equals(band)&&validCount(count);
        if(this==JIGSAW_SUDOKU)return "beginner".equals(band)?count==36:"easy".equals(band)&&validCount(count);
        if(this==DOTS)return "beginner".equals(band)?count==16||count==25:"easy".equals(band)&&validCount(count);
        if(this==FUTOSHIKI)return "beginner".equals(band)?count==16||count==25:"easy".equals(band)&&(count==25||count==36||count==49);
        if(this!=BINARY)return validCount(count);
        return "beginner".equals(band)?count==36||count==64:"medium".equals(band)&&(count==100||count==144);
    }
    int minSymbol(){return usesZero()?0:1;}
    int maxSymbol(int count) {
        if(usesMarkGrid()){if(!validCount(count))throw new IllegalArgumentException("Invalid mark grid cardinality");return 1;}
        if(this==BINARY){if(!validCount(count))throw new IllegalArgumentException("Invalid Binary Puzzle cardinality");return 1;}
        if(this==SKYSCRAPERS){
            if(count==16)return 4;if(count==36)return 6;if(count==49)return 7;
            throw new IllegalArgumentException("Invalid Skyscrapers cardinality");
        }
        if(this==FUTOSHIKI||this==DOTS){
            if(count==16)return 4;if(count==25)return 5;if(count==36)return 6;if(count==49)return 7;
            throw new IllegalArgumentException("Invalid adjacent-clue cardinality");
        }
        if(this==CAGE_MATH){
            if(count==16)return 4;if(count==25)return 5;if(count==36)return 6;
            throw new IllegalArgumentException("Invalid Cage Math cardinality");
        }
        if(this==SUM_CAGES){
            if(count==36)return 6;if(count==81)return 9;
            throw new IllegalArgumentException("Invalid Sum Cages cardinality");
        }
        if(this==JIGSAW_SUDOKU){
            if(count==36)return 6;if(count==49)return 7;if(count==64)return 8;
            throw new IllegalArgumentException("Invalid Jigsaw Sudoku cardinality");
        }
        if(this==LATIN){
            if(count==25)return 5;if(count==36)return 6;if(count==49)return 7;if(count==64)return 8;
            throw new IllegalArgumentException("Invalid Latin Square cardinality");
        }
        return this==SUDOKU?9:count;
    }
    String displayName(Locale locale) {
        if(this==NONOGRAM)return "Nonogram";
        if(this==QUEENS)return "Queens";
        if(this==LIGHT_UP)return "Light Up";
        if(this==LONE_NUMBERS)return "Lone Numbers";
        return this==CAGE_MATH?"Cage Math":this==SUM_CAGES?"Sum Cages":this==JIGSAW_SUDOKU?(locale!=null&&"JP".equalsIgnoreCase(locale.getCountry())?"Jigsaw Number Place":"Jigsaw Sudoku"):this==MAGIC?"Magic Square":this==SKYSCRAPERS?"Skyscrapers":this==DOTS?"Dots":this==FUTOSHIKI?"Futoshiki":this==BINARY?"Binary Puzzle":this==LATIN?"Latin Square":this==KNIGHT?"Knight\'s Tour":locale!=null&&"JP".equalsIgnoreCase(locale.getCountry())?"Number Place":"Sudoku";
    }
}
