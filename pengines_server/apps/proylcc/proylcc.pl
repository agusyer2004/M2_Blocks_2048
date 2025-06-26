:- module(proylcc, 
	[  
		randomBlock/2,
		shoot/5,
		shootWithCombo/6
	]).

%randomBlock(+Grid, -Block) 
randomBlock(Grid, Block) :-
    maxBlock(Grid,Max),
    allowed_range(Max, Range),
    random_member(Block, Range).

% allowed_range(+Max, -Range)
allowed_range(Max, Range) :-
    ( Max < 16    -> Range = [2,4,8]
    ; Max < 32    -> Range = [2,4,8,16]
    ; Max < 64    -> Range = [2,4,8,16,32]
    ; Max < 1024  -> Range = [2,4,8,16,32,64]
    ; Max < 2048  -> Range = [4,8,16,32,64,128]
    ; Max < 4096  -> Range = [8,16,32,64,128,256,512]
    ; Max < 16384 -> Range = [16,32,64,128,256,512,1024]
    ;               Range = [32,64,128,256,512,1024,2048]
    ).

%maxBlock(+Grid, -Max)
maxBlock(List, Max) :-
    exclude(=( - ), List, OnlyNumbers),
    ( OnlyNumbers = [] -> Max = 0
    ; maxBlock_aux(OnlyNumbers, Max)
    ).

maxBlock_aux([H|T], Max) :- maxBlock_aux(T, H, Max).
maxBlock_aux([], Max, Max).
maxBlock_aux([H|T], Acc, Max) :-
    H > Acc, !,
    maxBlock_aux(T, H, Max).
maxBlock_aux([H|T], Acc, Max) :-
    H =< Acc,
    maxBlock_aux(T, Acc, Max).

/**
 * shoot(+Block, +Column, +Grid, +NumOfColumns, -Effects) 
 * Effects es la lista de efectos representando el resultado de insertar Block en Column
 * y procesar todas las combinaciones resultantes, con gravedad aplicada después de cada combinación.
 */
shoot(Number, ColumnIndex, Grid, NumCols, Effects) :-
    insert_number(Grid, ColumnIndex, NumCols, Number, GridAfterInsert, _),
    EffectsStep1 = effect(GridAfterInsert, []),
    process_combinations_with_gravity(GridAfterInsert, NumCols, CombinationEffects),
    
    % Obtener la grilla final después de todas las combinaciones
    last_grid_from_effects([EffectsStep1|CombinationEffects], FinalGrid),
    
    % Procesar eliminaciones y nuevas combinaciones recursivamente
    process_elimination_and_combinations(FinalGrid, NumCols, EliminationEffects),
    
    % Combinar todos los efectos
    append([EffectsStep1], CombinationEffects, TempEffects),
    append(TempEffects, EliminationEffects, Effects).

/**
 * shootWithCombo(+Block, +Column, +Grid, +NumOfColumns, -Effects, -ComboCount) 
 * Similar a shoot/5 pero también cuenta el número total de combinaciones realizadas
 */
shootWithCombo(Number, ColumnIndex, Grid, NumCols, Effects, ComboCount) :-
    insert_number(Grid, ColumnIndex, NumCols, Number, GridAfterInsert, _),
    EffectsStep1 = effect(GridAfterInsert, []),
    process_combinations_with_gravity_and_combo(GridAfterInsert, NumCols, CombinationEffects, CombinationCombo),
    
    % Obtener la grilla final después de todas las combinaciones
    last_grid_from_effects([EffectsStep1|CombinationEffects], FinalGrid),
    
    % Procesar eliminaciones y nuevas combinaciones recursivamente con combo
    process_elimination_and_combinations_with_combo(FinalGrid, NumCols, EliminationEffects, EliminationCombo),
    
    % El combo total es la suma de ambas fases
    ComboCount is CombinationCombo + EliminationCombo,
    
    % Combinar todos los efectos
    append([EffectsStep1], CombinationEffects, TempEffects),
    append(TempEffects, EliminationEffects, Effects).

insert_number(Grid, Column, NumCols, Num, NewGrid, RowIndex) :-
    find_insert_row(Grid, Column, NumCols, 1, RowIndex),
    index(Grid, RowIndex, Column, NumCols, Index),
    replace_at(Grid, Index, Num, NewGrid).

find_insert_row(Grid, Column, NumCols, Row, Row) :-
    index(Grid, Row, Column, NumCols, Index),
    nth0(Index, Grid, '-'), !.

find_insert_row(Grid, Column, NumCols, Row, ResultRow) :-
    Row1 is Row + 1,
    find_insert_row(Grid, Column, NumCols, Row1, ResultRow).

% apply_upward_gravity(+Grid, +NumCols, -NewGrid)
apply_upward_gravity(Grid, NumCols, NewGrid) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    apply_gravity_all_columns(Grid, NumCols, NumRows, 1, NewGrid).

% apply_gravity_all_columns(+Grid, +NumCols, +NumRows, +CurrentCol, -NewGrid)
apply_gravity_all_columns(Grid, NumCols, _, Col, NewGrid) :-
    Col > NumCols, !,
    NewGrid = Grid.

apply_gravity_all_columns(Grid, NumCols, NumRows, Col, NewGrid) :-
    Col =< NumCols,
    apply_gravity_column(Grid, NumCols, NumRows, Col, TempGrid),
    NextCol is Col + 1,
    apply_gravity_all_columns(TempGrid, NumCols, NumRows, NextCol, NewGrid).

% apply_gravity_column(+Grid, +NumCols, +NumRows, +Col, -NewGrid)
apply_gravity_column(Grid, NumCols, NumRows, Col, NewGrid) :-
    extract_column_values(Grid, NumCols, NumRows, Col, 1, [], Values),
    exclude(=('-'), Values, NonEmptyValues),
    length(NonEmptyValues, NumNonEmpty),
    NumEmpty is NumRows - NumNonEmpty,
    append(NonEmptyValues, EmptyList, NewColumnValues),
    length(EmptyList, NumEmpty),
    maplist(=('-'), EmptyList),
    place_column_values(Grid, NumCols, Col, 1, NewColumnValues, NewGrid).

% extract_column_values(+Grid, +NumCols, +NumRows, +Col, +Row, +Acc, -Values)
extract_column_values(_, _, NumRows, _, Row, Acc, Values) :-
    Row > NumRows, !,
    reverse(Acc, Values).

extract_column_values(Grid, NumCols, NumRows, Col, Row, Acc, Values) :-
    Row =< NumRows,
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Value),
    NextRow is Row + 1,
    extract_column_values(Grid, NumCols, NumRows, Col, NextRow, [Value|Acc], Values).

% place_column_values(+Grid, +NumCols, +Col, +Row, +Values, -NewGrid)
place_column_values(Grid, _, _, _, [], Grid) :- !.

place_column_values(Grid, NumCols, Col, Row, [Value|RestValues], NewGrid) :-
    index(Grid, Row, Col, NumCols, Index),
    replace_at(Grid, Index, Value, TempGrid),
    NextRow is Row + 1,
    place_column_values(TempGrid, NumCols, Col, NextRow, RestValues, NewGrid).

% process_combinations_with_gravity(+Grid, +NumCols, -Effects)
process_combinations_with_gravity(Grid, NumCols, Effects) :-
    find_all_valid_patterns(Grid, NumCols, Patterns),
    Patterns \= [],
    !,
    process_all_patterns_simultaneously(Grid, Patterns, NumCols, GridAfterPatterns, TotalNewValue),
    apply_upward_gravity(GridAfterPatterns, NumCols, GridAfterGravity),
    
    % Solo crear efecto de gravedad si realmente cambió algo
    (   GridAfterPatterns == GridAfterGravity ->
        % No hubo cambios por gravedad
        CombinationEffect = effect(GridAfterGravity, [newBlock(TotalNewValue)]),
        process_combinations_with_gravity(GridAfterGravity, NumCols, RestEffects),
        Effects = [CombinationEffect | RestEffects]
    ;   % Hubo cambios por gravedad
        CombinationEffect = effect(GridAfterPatterns, [newBlock(TotalNewValue)]),
        GravityEffect = effect(GridAfterGravity, []),
        process_combinations_with_gravity(GridAfterGravity, NumCols, RestEffects),
        Effects = [CombinationEffect, GravityEffect | RestEffects]
    ).

process_combinations_with_gravity(_, _, []).

% process_combinations_with_gravity_and_combo(+Grid, +NumCols, -Effects, -ComboCount)
% Versión que cuenta las combinaciones realizadas (1 por cada patrón válido)
process_combinations_with_gravity_and_combo(Grid, NumCols, Effects, ComboCount) :-
    find_all_valid_patterns(Grid, NumCols, Patterns),
    Patterns \= [],
    !,
    % Cada patrón válido cuenta como 1 combinación, sin importar su tamaño
    length(Patterns, CurrentCombo),
    
    process_all_patterns_simultaneously(Grid, Patterns, NumCols, GridAfterPatterns, TotalNewValue),
    apply_upward_gravity(GridAfterPatterns, NumCols, GridAfterGravity),
    
    % Solo crear efecto de gravedad si realmente cambió algo
    (   GridAfterPatterns == GridAfterGravity ->
        % No hubo cambios por gravedad
        CombinationEffect = effect(GridAfterGravity, [newBlock(TotalNewValue), combo(CurrentCombo)]),
        process_combinations_with_gravity_and_combo(GridAfterGravity, NumCols, RestEffects, RestCombo),
        Effects = [CombinationEffect | RestEffects],
        ComboCount is CurrentCombo + RestCombo
    ;   % Hubo cambios por gravedad
        CombinationEffect = effect(GridAfterPatterns, [newBlock(TotalNewValue), combo(CurrentCombo)]),
        GravityEffect = effect(GridAfterGravity, []),
        process_combinations_with_gravity_and_combo(GridAfterGravity, NumCols, RestEffects, RestCombo),
        Effects = [CombinationEffect, GravityEffect | RestEffects],
        ComboCount is CurrentCombo + RestCombo
    ).

process_combinations_with_gravity_and_combo(_, _, [], 0).

% find_all_valid_patterns(+Grid, +NumCols, -ValidPatterns)
% Implementación simple que elimina duplicados por posiciones
find_all_valid_patterns(Grid, NumCols, ValidPatterns) :-
    % Buscar TODOS los patrones sin restricciones
    findall(Pattern, find_any_t_pattern(Grid, NumCols, Pattern), TPatterns),
    findall(Pattern, find_any_l_pattern(Grid, NumCols, Pattern), LPatterns),
    findall(Pattern, find_any_vertical_pattern(Grid, NumCols, Pattern), VPatterns),
    findall(Pattern, find_any_horizontal_pattern(Grid, NumCols, Pattern), HPatterns),
    
    % Combinar todos los patrones
    append(TPatterns, LPatterns, TLPatterns),
    append(TLPatterns, VPatterns, TLVPatterns),
    append(TLVPatterns, HPatterns, AllPatterns),
    
    % Eliminar duplicados y patrones que se solapan
    remove_duplicate_and_overlapping_patterns(AllPatterns, ValidPatterns).

% remove_duplicate_and_overlapping_patterns(+AllPatterns, -UniquePatterns)
% Elimina patrones duplicados (con las mismas posiciones) y que se solapan
remove_duplicate_and_overlapping_patterns(AllPatterns, UniquePatterns) :-
    remove_duplicates_by_positions(AllPatterns, NoDuplicates),
    remove_overlapping_patterns(NoDuplicates, UniquePatterns).

% remove_duplicates_by_positions(+Patterns, -UniquePatterns)
% Elimina patrones que tienen exactamente las mismas posiciones
remove_duplicates_by_positions([], []).
remove_duplicates_by_positions([Pattern|Rest], [Pattern|UniqueRest]) :-
    get_pattern_positions(Pattern, Positions),
    exclude(has_same_positions(Positions), Rest, FilteredRest),
    remove_duplicates_by_positions(FilteredRest, UniqueRest).

% has_same_positions(+Positions, +Pattern)
% Verifica si un patrón tiene las mismas posiciones
has_same_positions(Positions, Pattern) :-
    get_pattern_positions(Pattern, OtherPositions),
    same_positions_set(Positions, OtherPositions).

% same_positions_set(+Positions1, +Positions2)
% Verifica si dos listas de posiciones son iguales (sin importar el orden)
same_positions_set(Positions1, Positions2) :-
    length(Positions1, Len),
    length(Positions2, Len),
    forall(member(Pos, Positions1), member(Pos, Positions2)),
    forall(member(Pos, Positions2), member(Pos, Positions1)).

% remove_overlapping_patterns(+Patterns, -NonOverlappingPatterns)
% Elimina patrones que se solapan, priorizando T > L > V > H
remove_overlapping_patterns(Patterns, NonOverlappingPatterns) :-
    % Separar por tipo con prioridad: T > L > V > H
    include(is_t_pattern, Patterns, TPatterns),
    include(is_l_pattern, Patterns, LPatterns),
    include(is_v_pattern, Patterns, VPatterns),
    include(is_h_pattern, Patterns, HPatterns),
    
    % Procesar en orden de prioridad
    get_all_used_positions(TPatterns, UsedByT),
    exclude_overlapping(LPatterns, UsedByT, LPatternsFiltered),
    
    append(TPatterns, LPatternsFiltered, TLPatterns),
    get_all_used_positions(TLPatterns, UsedByTL),
    exclude_overlapping(VPatterns, UsedByTL, VPatternsFiltered),
    
    append(TLPatterns, VPatternsFiltered, TLVPatterns),
    get_all_used_positions(TLVPatterns, UsedByTLV),
    exclude_overlapping(HPatterns, UsedByTLV, HPatternsFiltered),
    
    append(TLVPatterns, HPatternsFiltered, NonOverlappingPatterns).

% exclude_overlapping(+Patterns, +UsedPositions, -FilteredPatterns)
exclude_overlapping([], _, []).
exclude_overlapping([Pattern|Rest], UsedPositions, FilteredPatterns) :-
    get_pattern_positions(Pattern, Positions),
    (   positions_overlap(Positions, UsedPositions) ->
        exclude_overlapping(Rest, UsedPositions, FilteredPatterns)
    ;   FilteredPatterns = [Pattern|RestFiltered],
        exclude_overlapping(Rest, UsedPositions, RestFiltered)
    ).

% Predicados auxiliares para identificar tipos de patrones
is_t_pattern(t_shape(_, _)).
is_l_pattern(l_shape(_, _)).
is_v_pattern(vertical_line(_, _)).
is_h_pattern(horizontal_line(_, _)).

% Predicados originales simplificados (volvemos a la versión simple)
find_any_t_pattern(Grid, NumCols, Pattern) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    between(1, NumRows, Row),
    between(1, NumCols, Col),
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Num),
    Num \= '-',
    find_t_shape(Grid, Row, Col, NumCols, Num, Pattern).

find_any_l_pattern(Grid, NumCols, Pattern) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    between(1, NumRows, Row),
    between(1, NumCols, Col),
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Num),
    Num \= '-',
    find_l_shape(Grid, Row, Col, NumCols, Num, Pattern).

find_any_vertical_pattern(Grid, NumCols, Pattern) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    between(1, NumRows, Row),
    between(1, NumCols, Col),
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Num),
    Num \= '-',
    find_vertical_line(Grid, Row, Col, NumCols, Num, Pattern).

find_any_horizontal_pattern(Grid, NumCols, Pattern) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    between(1, NumRows, Row),
    between(1, NumCols, Col),
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Num),
    Num \= '-',
    find_horizontal_line(Grid, Row, Col, NumCols, Num, Pattern).

% get_all_used_positions(+Patterns, -AllPositions)
get_all_used_positions(Patterns, AllPositions) :-
    findall(Pos, (member(Pattern, Patterns), 
                  get_pattern_positions(Pattern, Positions),
                  member(Pos, Positions)), AllPositions).

% positions_overlap(+Positions1, +Positions2)
positions_overlap(Positions1, Positions2) :-
    member(Pos, Positions1),
    member(Pos, Positions2),
    !.

% get_pattern_positions(+Pattern, -Positions)
get_pattern_positions(horizontal_line(_, Positions), Positions).
get_pattern_positions(vertical_line(_, Positions), Positions).
get_pattern_positions(l_shape(_, Positions), Positions).
get_pattern_positions(t_shape(_, Positions), Positions).

% process_all_patterns_simultaneously(+Grid, +Patterns, +NumCols, -NewGrid, -TotalNewValue)
process_all_patterns_simultaneously(Grid, Patterns, NumCols, NewGrid, TotalNewValue) :-
    process_patterns_list(Grid, Patterns, NumCols, NewGrid, 0, TotalNewValue).

% process_patterns_list(+Grid, +Patterns, +NumCols, -NewGrid, +AccValue, -TotalValue)
process_patterns_list(Grid, [], _, Grid, TotalValue, TotalValue).
process_patterns_list(Grid, [Pattern|RestPatterns], NumCols, FinalGrid, AccValue, TotalValue) :-
    process_pattern(Grid, Pattern, NumCols, TempGrid, NewValue, _, _),
    NewAccValue is AccValue + NewValue,
    process_patterns_list(TempGrid, RestPatterns, NumCols, FinalGrid, NewAccValue, TotalValue).

%find_horizontal_line(+Grid, +Row, +Col, +NumCols, +Num, -Pattern)
find_horizontal_line(Grid, Row, Col, NumCols, Num, horizontal_line(Num, Positions)) :-
    find_horizontal_extent(Grid, Row, Col, NumCols, Num, LeftCol, RightCol),
    Length is RightCol - LeftCol + 1,
    Length >= 2,
    findall([Row, C], between(LeftCol, RightCol, C), Positions).

%find_horizontal_extent(+Grid, +Row, +Col, +NumCols, +Num, -LeftCol, -RightCol)
find_horizontal_extent(Grid, Row, Col, NumCols, Num, LeftCol, RightCol) :-
    find_leftmost(Grid, Row, Col, NumCols, Num, LeftCol),
    find_rightmost(Grid, Row, Col, NumCols, Num, RightCol).

%find_leftmost(+Grid, +Row, +Col, +NumCols, +Num, -LeftCol)
find_leftmost(Grid, Row, Col, NumCols, Num, LeftCol) :-
    Col1 is Col - 1,
    Col1 >= 1,
    index(Grid, Row, Col1, NumCols, Index),
    nth0(Index, Grid, Num),
    !,
    find_leftmost(Grid, Row, Col1, NumCols, Num, LeftCol).
find_leftmost(_, _, Col, _, _, Col).

%find_rightmost(+Grid, +Row, +Col, +NumCols, +Num, -RightCol)
find_rightmost(Grid, Row, Col, NumCols, Num, RightCol) :-
    Col1 is Col + 1,
    Col1 =< NumCols,
    index(Grid, Row, Col1, NumCols, Index),
    nth0(Index, Grid, Num),
    !,
    find_rightmost(Grid, Row, Col1, NumCols, Num, RightCol).
find_rightmost(_, _, Col, _, _, Col).

%find_vertical_line(+Grid, +Row, +Col, +NumCols, +Num, -Pattern)
find_vertical_line(Grid, Row, Col, NumCols, Num, vertical_line(Num, Positions)) :-
    find_vertical_extent(Grid, Row, Col, NumCols, Num, TopRow, BottomRow),
    Length is BottomRow - TopRow + 1,
    Length >= 2,
    findall([R, Col], between(TopRow, BottomRow, R), Positions).

%find_vertical_extent(+Grid, +Row, +Col, +NumCols, +Num, -TopRow, -BottomRow)
find_vertical_extent(Grid, Row, Col, NumCols, Num, TopRow, BottomRow) :-
    find_topmost(Grid, Row, Col, NumCols, Num, TopRow),
    find_bottommost(Grid, Row, Col, NumCols, Num, BottomRow).

%find_topmost(+Grid, +Row, +Col, +NumCols, +Num, -TopRow)
find_topmost(Grid, Row, Col, NumCols, Num, TopRow) :-
    Row1 is Row - 1,
    Row1 >= 1,
    index(Grid, Row1, Col, NumCols, Index),
    nth0(Index, Grid, Num),
    !,
    find_topmost(Grid, Row1, Col, NumCols, Num, TopRow).
find_topmost(_, Row, _, _, _, Row).

%find_bottommost(+Grid, +Row, +Col, +NumCols, +Num, -BottomRow)
find_bottommost(Grid, Row, Col, NumCols, Num, BottomRow) :-
    Row1 is Row + 1,
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    Row1 =< NumRows,
    index(Grid, Row1, Col, NumCols, Index),
    nth0(Index, Grid, Num),
    !,
    find_bottommost(Grid, Row1, Col, NumCols, Num, BottomRow).
find_bottommost(_, Row, _, _, _, Row).

%find_l_shape(+Grid, +Row, +Col, +NumCols, +Num, -Pattern)
find_l_shape(Grid, Row, Col, NumCols, Num, l_shape(Num, Positions)) :-
    % L hacia la derecha y abajo
    check_position(Grid, Row, Col, NumCols, Num),
    check_position(Grid, Row, Col + 1, NumCols, Num),
    check_position(Grid, Row + 1, Col, NumCols, Num),
    Positions = [[Row, Col], [Row, Col + 1], [Row + 1, Col]].

find_l_shape(Grid, Row, Col, NumCols, Num, l_shape(Num, Positions)) :-
    % L hacia la izquierda y abajo
    check_position(Grid, Row, Col, NumCols, Num),
    check_position(Grid, Row, Col - 1, NumCols, Num),
    check_position(Grid, Row + 1, Col, NumCols, Num),
    Positions = [[Row, Col], [Row, Col - 1], [Row + 1, Col]].

find_l_shape(Grid, Row, Col, NumCols, Num, l_shape(Num, Positions)) :-
    % L hacia la derecha y arriba
    check_position(Grid, Row, Col, NumCols, Num),
    check_position(Grid, Row, Col + 1, NumCols, Num),
    check_position(Grid, Row - 1, Col, NumCols, Num),
    Positions = [[Row, Col], [Row, Col + 1], [Row - 1, Col]].

find_l_shape(Grid, Row, Col, NumCols, Num, l_shape(Num, Positions)) :-
    % L hacia la izquierda y arriba
    check_position(Grid, Row, Col, NumCols, Num),
    check_position(Grid, Row, Col - 1, NumCols, Num),
    check_position(Grid, Row - 1, Col, NumCols, Num),
    Positions = [[Row, Col], [Row, Col - 1], [Row - 1, Col]].

%find_t_shape(+Grid, +Row, +Col, +NumCols, +Num, -Pattern)
find_t_shape(Grid, Row, Col, NumCols, Num, t_shape(Num, Positions)) :-
    % T con base arriba
    check_position(Grid, Row, Col, NumCols, Num),
    check_position(Grid, Row - 1, Col, NumCols, Num),
    check_position(Grid, Row, Col - 1, NumCols, Num),
    check_position(Grid, Row, Col + 1, NumCols, Num),
    Positions = [[Row, Col], [Row - 1, Col], [Row, Col - 1], [Row, Col + 1]].

find_t_shape(Grid, Row, Col, NumCols, Num, t_shape(Num, Positions)) :-
    % T con base abajo
    check_position(Grid, Row, Col, NumCols, Num),
    check_position(Grid, Row + 1, Col, NumCols, Num),
    check_position(Grid, Row, Col - 1, NumCols, Num),
    check_position(Grid, Row, Col + 1, NumCols, Num),
    Positions = [[Row, Col], [Row + 1, Col], [Row, Col - 1], [Row, Col + 1]].

find_t_shape(Grid, Row, Col, NumCols, Num, t_shape(Num, Positions)) :-
    % T con base izquierda
    check_position(Grid, Row, Col, NumCols, Num),
    check_position(Grid, Row, Col - 1, NumCols, Num),
    check_position(Grid, Row - 1, Col, NumCols, Num),
    check_position(Grid, Row + 1, Col, NumCols, Num),
    Positions = [[Row, Col], [Row, Col - 1], [Row - 1, Col], [Row + 1, Col]].

find_t_shape(Grid, Row, Col, NumCols, Num, t_shape(Num, Positions)) :-
    % T con base derecha
    check_position(Grid, Row, Col, NumCols, Num),
    check_position(Grid, Row, Col + 1, NumCols, Num),
    check_position(Grid, Row - 1, Col, NumCols, Num),
    check_position(Grid, Row + 1, Col, NumCols, Num),
    Positions = [[Row, Col], [Row, Col + 1], [Row - 1, Col], [Row + 1, Col]].

%check_position(+Grid, +Row, +Col, +NumCols, +Num)
check_position(Grid, Row, Col, NumCols, Num) :-
    Row >= 1, Col >= 1, Col =< NumCols,
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    Row =< NumRows,
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Num).

%process_pattern(+Grid, +Pattern, +NumCols, -NewGrid, -NewValue, -NewRow, -NewCol)
process_pattern(Grid, horizontal_line(Num, Positions), NumCols, NewGrid, NewValue, NewRow, NewCol) :-
    length(Positions, Count),
    NewValue is Num * (2 ^ (Count - 1)),
    Positions = [[Row, FirstCol]|_],
    last(Positions, [_, LastCol]),
    NewCol is (FirstCol + LastCol) // 2,
    NewRow = Row,
    clear_positions(Grid, Positions, NumCols, TempGrid),
    index(Grid, NewRow, NewCol, NumCols, NewIndex),
    replace_at(TempGrid, NewIndex, NewValue, NewGrid).

process_pattern(Grid, vertical_line(Num, Positions), NumCols, NewGrid, NewValue, NewRow, NewCol) :-
    length(Positions, Count),
    NewValue is Num * (2 ^ (Count - 1)),
    Positions = [[FirstRow, Col]|_],
    last(Positions, [LastRow, _]),
    NewRow is (FirstRow + LastRow) // 2,
    NewCol = Col,
    clear_positions(Grid, Positions, NumCols, TempGrid),
    index(Grid, NewRow, NewCol, NumCols, NewIndex),
    replace_at(TempGrid, NewIndex, NewValue, NewGrid).

process_pattern(Grid, l_shape(Num, Positions), NumCols, NewGrid, NewValue, NewRow, NewCol) :-
    length(Positions, Count),
    NewValue is Num * (2 ^ (Count - 1)),
    Positions = [[Row, Col]|_],
    NewRow = Row,
    NewCol = Col,
    clear_positions(Grid, Positions, NumCols, TempGrid),
    index(Grid, NewRow, NewCol, NumCols, NewIndex),
    replace_at(TempGrid, NewIndex, NewValue, NewGrid).

process_pattern(Grid, t_shape(Num, Positions), NumCols, NewGrid, NewValue, NewRow, NewCol) :-
    length(Positions, Count),
    NewValue is Num * (2 ^ (Count - 1)),
    Positions = [[Row, Col]|_],
    NewRow = Row,
    NewCol = Col,
    clear_positions(Grid, Positions, NumCols, TempGrid),
    index(Grid, NewRow, NewCol, NumCols, NewIndex),
    replace_at(TempGrid, NewIndex, NewValue, NewGrid).

%clear_positions(+Grid, +Positions, +NumCols, -NewGrid)
clear_positions(Grid, [], _, Grid).
clear_positions(Grid, [[Row, Col]|Rest], NumCols, NewGrid) :-
    index(Grid, Row, Col, NumCols, Index),
    replace_at(Grid, Index, '-', TempGrid),
    clear_positions(TempGrid, Rest, NumCols, NewGrid).

%index(+Grid, +Row, +Col, +NumCols, -Index)
index(_, Row, Col, NumCols, Index) :-
    Index is (Row - 1) * NumCols + (Col - 1).

%replace_at(+Grid, +Index, +Element, -NewGrid)
replace_at([_|T], 0, X, [X|T]).
replace_at([H|T], I, X, [H|R]) :-
    I > 0,
    I1 is I - 1,
    replace_at(T, I1, X, R).

% last_grid_from_effects(+Effects, -LastGrid)
% Extrae la grilla del último efecto
last_grid_from_effects([effect(Grid, _)], Grid) :- !.
last_grid_from_effects([_|Rest], LastGrid) :-
    last_grid_from_effects(Rest, LastGrid).

% eliminate_outdated_blocks(+Grid, +NumCols, -NewGrid, -EliminatedBlocks)
% Elimina bloques que son menores al primer elemento del allowed_range actual
eliminate_outdated_blocks(Grid, _, NewGrid, EliminatedBlocks) :-
    maxBlock(Grid, MaxValue),
    allowed_range(MaxValue, AllowedRange),
    AllowedRange = [MinAllowed|_],
    
    % Encontrar todos los bloques que deben ser eliminados
    findall(Block, (member(Block, Grid), Block \= '-', Block < MinAllowed), EliminatedBlocksTemp),
    sort(EliminatedBlocksTemp, EliminatedBlocks), % Remover duplicados
    
    % Reemplazar bloques eliminados con '-'
    replace_eliminated_blocks(Grid, EliminatedBlocks, NewGrid).

% replace_eliminated_blocks(+Grid, +EliminatedBlocks, -NewGrid)
replace_eliminated_blocks([], _, []).
replace_eliminated_blocks([Block|RestGrid], EliminatedBlocks, [NewBlock|RestNewGrid]) :-
    (   member(Block, EliminatedBlocks) ->
        NewBlock = '-'
    ;   NewBlock = Block
    ),
    replace_eliminated_blocks(RestGrid, EliminatedBlocks, RestNewGrid).

% process_elimination_and_combinations(+Grid, +NumCols, -Effects)
% Procesa eliminaciones y nuevas combinaciones recursivamente
process_elimination_and_combinations(Grid, NumCols, Effects) :-
    % Eliminar bloques que ya no están permitidos
    eliminate_outdated_blocks(Grid, NumCols, GridAfterElimination, EliminatedBlocks),
    
    (   EliminatedBlocks = [] ->
        % No hubo eliminaciones, terminar
        Effects = []
    ;   % Hubo eliminaciones, continuar procesando
        apply_upward_gravity(GridAfterElimination, NumCols, GridAfterGravity),
        EliminationEffect = effect(GridAfterElimination, [eliminatedBlocks(EliminatedBlocks)]),
        GravityEffect = effect(GridAfterGravity, []),
        
        % Verificar si hay nuevas combinaciones después de la gravedad
        process_combinations_with_gravity(GridAfterGravity, NumCols, NewCombinationEffects),
        
        (   NewCombinationEffects = [] ->
            % No hay nuevas combinaciones
            Effects = [EliminationEffect, GravityEffect]
        ;   % Hay nuevas combinaciones, obtener la grilla final y continuar recursivamente
            last_grid_from_effects(NewCombinationEffects, FinalGridAfterNewCombinations),
            process_elimination_and_combinations(FinalGridAfterNewCombinations, NumCols, MoreEliminationEffects),
            
            % Combinar todos los efectos
            append([EliminationEffect, GravityEffect], NewCombinationEffects, TempEffects),
            append(TempEffects, MoreEliminationEffects, Effects)
        )
    ).

% process_elimination_and_combinations_with_combo(+Grid, +NumCols, -Effects, -ComboCount)
% Procesa eliminaciones y nuevas combinaciones recursivamente contando combos
process_elimination_and_combinations_with_combo(Grid, NumCols, Effects, ComboCount) :-
    % Eliminar bloques que ya no están permitidos
    eliminate_outdated_blocks(Grid, NumCols, GridAfterElimination, EliminatedBlocks),
    
    (   EliminatedBlocks = [] ->
        % No hubo eliminaciones, terminar
        Effects = [],
        ComboCount = 0
    ;   % Hubo eliminaciones, continuar procesando
        apply_upward_gravity(GridAfterElimination, NumCols, GridAfterGravity),
        EliminationEffect = effect(GridAfterElimination, [eliminatedBlocks(EliminatedBlocks)]),
        GravityEffect = effect(GridAfterGravity, []),
        
        % Verificar si hay nuevas combinaciones después de la gravedad con combo
        process_combinations_with_gravity_and_combo(GridAfterGravity, NumCols, NewCombinationEffects, NewComboCount),
        
        (   NewCombinationEffects = [] ->
            % No hay nuevas combinaciones
            Effects = [EliminationEffect, GravityEffect],
            ComboCount = 0
        ;   % Hay nuevas combinaciones, obtener la grilla final y continuar recursivamente
            last_grid_from_effects(NewCombinationEffects, FinalGridAfterNewCombinations),
            process_elimination_and_combinations_with_combo(FinalGridAfterNewCombinations, NumCols, MoreEliminationEffects, MoreComboCount),
            
            % Combinar todos los efectos y sumar combos
            append([EliminationEffect, GravityEffect], NewCombinationEffects, TempEffects),
            append(TempEffects, MoreEliminationEffects, Effects),
            ComboCount is NewComboCount + MoreComboCount
        )
    ).