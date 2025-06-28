:- module(init, [ init/2 ]).

/**
 * init(-Grid, -NumOfColumns).
 * 
 * Predicado especificando la grilla inicial, que será mostrada al comienzo del juego, donde
 * Grid es una lista con los números que conforman la grilla, y NumOfColumns es la cantidad de columnas, 
 * determinando las dimensiones de la misma.
 */

init([
    512,256,8,64,32,
    128,64,-,4,256,
    -,32,-,-,2,
    -,16,-,-,16,
    -,8,-,-,2,
    -,512,-,-,4,
    -,-,-,-,-
], 5).