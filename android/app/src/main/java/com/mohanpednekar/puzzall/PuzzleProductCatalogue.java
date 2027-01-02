// Generated from config/puzzle-catalogue.json; do not hand-edit.
package com.mohanpednekar.puzzall;
final class PuzzleProductCatalogue {
    private static final java.util.Set<String> RELEASED=java.util.Collections.unmodifiableSet(new java.util.HashSet<>(java.util.Arrays.asList("sudoku","futoshiki","takuzu","nonogram","latinSquare","magicSquare","maze","pegSolitaire","shapeFit","sowing","queens","mapColouring","knightsTour","storehouseSowing","towerOfHanoi","waterJugs","skyscrapers","kropki","jigsawSudoku","sumCages","cageMath","lightUp","loneNumbers")));
    static boolean isReleased(String id){return RELEASED.contains(id);}
    static java.util.Set<String> releasedIds(){return RELEASED;}
}
