:- module(proylcc, 
	[  
		randomBlock/2,
		shoot/6,
        generate_hints/4,
        get_best_move/4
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
    ; Max >= 16384 -> 
        BaseRange = [32,64,128,256,512,1024,2048],
        calculate_dynamic_range(Max, 16384, BaseRange, Range)
    ).

% calculate_dynamic_range(+Max, +CurrentThreshold, +CurrentRange, -FinalRange)
calculate_dynamic_range(Max, CurrentThreshold, CurrentRange, FinalRange) :-
    NextThreshold is CurrentThreshold * 2,
    ( Max >= NextThreshold ->
        CurrentRange = [_|RestRange], 
        last(CurrentRange, LastElement),
        NextElement is LastElement * 2,
        append(RestRange, [NextElement], NewRange),
        calculate_dynamic_range(Max, NextThreshold, NewRange, FinalRange)
    ;
        FinalRange = CurrentRange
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
 * shoot(+Block, +Column, +Grid, +NumOfColumns, -Effects, -ComboCount). 
 * Effects es la lista de efectos representando el resultado de insertar Block en Column
 * y procesar todas las combinaciones resultantes, con gravedad aplicada después de cada combinación.
 */
shoot(Number, ColumnIndex, Grid, NumCols, Effects, ComboCount) :-
    insert_number(Grid, ColumnIndex, NumCols, Number, GridAfterInsert, _),
    EffectsStep1 = effect(GridAfterInsert, []),
    process_combinations_with_gravity(GridAfterInsert, NumCols, ColumnIndex, CombinationEffects, CombinationCombo),
    last_grid_from_effects([EffectsStep1|CombinationEffects], FinalGrid),
    process_elimination_and_combinations(FinalGrid, NumCols, ColumnIndex, EliminationEffects, EliminationCombo),
    ComboCount is CombinationCombo + EliminationCombo,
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

% process_combinations_with_gravity(+Grid, +NumCols, +PriorityCol, -Effects, -ComboCount)
process_combinations_with_gravity(Grid, NumCols, PriorityCol, Effects, ComboCount) :-
    find_all_valid_patterns(Grid, NumCols, Patterns),
    Patterns \= [],
    !,
    % Cada patrón válido cuenta como 1 combinación, sin importar su tamaño
    length(Patterns, CurrentCombo),
    
    process_all_patterns_simultaneously(Grid, Patterns, NumCols, PriorityCol, GridAfterPatterns, TotalNewValue, UpdatedPriorityCol),
    apply_upward_gravity(GridAfterPatterns, NumCols, GridAfterGravity),
    
    % Solo crear efecto de gravedad si realmente cambió algo
    (   GridAfterPatterns == GridAfterGravity ->
        % No hubo cambios por gravedad
        CombinationEffect = effect(GridAfterGravity, [newBlock(TotalNewValue), combo(CurrentCombo)]),
        process_combinations_with_gravity(GridAfterGravity, NumCols, UpdatedPriorityCol, RestEffects, RestCombo),
        Effects = [CombinationEffect | RestEffects],
        ComboCount is CurrentCombo + RestCombo
    ;   % Hubo cambios por gravedad
        CombinationEffect = effect(GridAfterPatterns, [newBlock(TotalNewValue), combo(CurrentCombo)]),
        GravityEffect = effect(GridAfterGravity, []),
        process_combinations_with_gravity(GridAfterGravity, NumCols, UpdatedPriorityCol, RestEffects, RestCombo),
        Effects = [CombinationEffect, GravityEffect | RestEffects],
        ComboCount is CurrentCombo + RestCombo
    ).

process_combinations_with_gravity(_, _, _, [], 0).

% find_all_valid_patterns(+Grid, +NumCols, -ValidPatterns)
find_all_valid_patterns(Grid, NumCols, ValidPatterns) :-
    findall(Pattern, find_pattern(Grid, NumCols, Pattern), AllPatterns),
    remove_duplicates_by_positions(AllPatterns, UniquePatterns),
    remove_overlapping_patterns_by_priority(UniquePatterns, ValidPatterns).

% find_pattern(+Grid, +NumCols, -Pattern)
find_pattern(Grid, NumCols, Pattern) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    between(1, NumRows, Row),
    between(1, NumCols, Col),
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Num),
    Num \= '-',
    (   find_t_shape(Grid, Row, Col, NumCols, Num, Pattern)
    ;   find_l_shape(Grid, Row, Col, NumCols, Num, Pattern)
    ;   find_vertical_line(Grid, Row, Col, NumCols, Num, Pattern)
    ;   find_horizontal_line(Grid, Row, Col, NumCols, Num, Pattern)
    ).

% remove_overlapping_patterns_by_priority(+Patterns, -ValidPatterns)
remove_overlapping_patterns_by_priority(Patterns, ValidPatterns) :-
    separate_patterns_by_type(Patterns, TPatterns, LPatterns, VPatterns, HPatterns),
    get_all_used_positions(TPatterns, UsedByT),
    exclude_overlapping(LPatterns, UsedByT, LPatternsFiltered),
    append(TPatterns, LPatternsFiltered, TLPatterns),
    get_all_used_positions(TLPatterns, UsedByTL),
    exclude_overlapping(VPatterns, UsedByTL, VPatternsFiltered),
    append(TLPatterns, VPatternsFiltered, TLVPatterns),
    get_all_used_positions(TLVPatterns, UsedByTLV),
    exclude_overlapping(HPatterns, UsedByTLV, HPatternsFiltered),
    append(TLVPatterns, HPatternsFiltered, ValidPatterns).

% separate_patterns_by_type(+Patterns, -TPatterns, -LPatterns, -VPatterns, -HPatterns)
separate_patterns_by_type([], [], [], [], []).
separate_patterns_by_type([Pattern|Rest], TPatterns, LPatterns, VPatterns, HPatterns) :-
    separate_patterns_by_type(Rest, RestT, RestL, RestV, RestH),
    (   Pattern = t_shape(_, _) -> TPatterns = [Pattern|RestT], LPatterns = RestL, VPatterns = RestV, HPatterns = RestH
    ;   Pattern = l_shape(_, _) -> TPatterns = RestT, LPatterns = [Pattern|RestL], VPatterns = RestV, HPatterns = RestH
    ;   Pattern = vertical_line(_, _) -> TPatterns = RestT, LPatterns = RestL, VPatterns = [Pattern|RestV], HPatterns = RestH
    ;   Pattern = horizontal_line(_, _) -> TPatterns = RestT, LPatterns = RestL, VPatterns = RestV, HPatterns = [Pattern|RestH]
    ;   TPatterns = RestT, LPatterns = RestL, VPatterns = RestV, HPatterns = RestH
    ).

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

% exclude_overlapping(+Patterns, +UsedPositions, -FilteredPatterns)
exclude_overlapping([], _, []).
exclude_overlapping([Pattern|Rest], UsedPositions, FilteredPatterns) :-
    get_pattern_positions(Pattern, Positions),
    (   positions_overlap(Positions, UsedPositions) ->
        exclude_overlapping(Rest, UsedPositions, FilteredPatterns)
    ;   FilteredPatterns = [Pattern|RestFiltered],
        exclude_overlapping(Rest, UsedPositions, RestFiltered)
    ).

% process_all_patterns_simultaneously(+Grid, +Patterns, +NumCols, +PriorityCol, -NewGrid, -TotalNewValue, -NewPriorityCol)
process_all_patterns_simultaneously(Grid, Patterns, NumCols, PriorityCol, NewGrid, TotalNewValue, NewPriorityCol) :-
    process_patterns_list(Grid, Patterns, NumCols, PriorityCol, NewGrid, 0, TotalNewValue, NewPriorityCol).

% process_patterns_list(+Grid, +Patterns, +NumCols, +PriorityCol, -NewGrid, +AccValue, -TotalValue, -NewPriorityCol)
process_patterns_list(Grid, [], _, PriorityCol, Grid, TotalValue, TotalValue, PriorityCol).
process_patterns_list(Grid, [Pattern|RestPatterns], NumCols, PriorityCol, FinalGrid, AccValue, TotalValue, FinalPriorityCol) :-
    process_pattern(Grid, Pattern, NumCols, PriorityCol, TempGrid, NewValue, _, _, UpdatedPriorityCol),
    NewAccValue is AccValue + NewValue,
    process_patterns_list(TempGrid, RestPatterns, NumCols, UpdatedPriorityCol, FinalGrid, NewAccValue, TotalValue, FinalPriorityCol).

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

%process_pattern(+Grid, +Pattern, +NumCols, +PriorityCol, -NewGrid, -NewValue, -NewRow, -NewCol, -UpdatedPriorityCol)
process_pattern(Grid, horizontal_line(Num, Positions), NumCols, PriorityCol, NewGrid, NewValue, NewRow, NewCol, PriorityCol) :-
    length(Positions, Count),
    NewValue is Num * (2 ^ (Count - 1)),
    Positions = [[Row, FirstCol]|_],
    last(Positions, [_, LastCol]),
    NewRow = Row,
    
    % Lógica clave: usar la columna prioritaria si está dentro del rango
    (   PriorityCol >= FirstCol, PriorityCol =< LastCol ->
        NewCol = PriorityCol
    ;   % Si no está en el rango, usar el centro como antes
        NewCol is (FirstCol + LastCol) // 2
    ),
    
    clear_positions(Grid, Positions, NumCols, TempGrid),
    index(Grid, NewRow, NewCol, NumCols, NewIndex),
    replace_at(TempGrid, NewIndex, NewValue, NewGrid).

process_pattern(Grid, vertical_line(Num, Positions), NumCols, _, NewGrid, NewValue, NewRow, NewCol, NewCol) :-
    length(Positions, Count),
    NewValue is Num * (2 ^ (Count - 1)),
    Positions = [[FirstRow, Col]|_],
    last(Positions, [LastRow, _]),
    NewRow is (FirstRow + LastRow) // 2,
    NewCol = Col,
    clear_positions(Grid, Positions, NumCols, TempGrid),
    index(Grid, NewRow, NewCol, NumCols, NewIndex),
    replace_at(TempGrid, NewIndex, NewValue, NewGrid).

process_pattern(Grid, l_shape(Num, Positions), NumCols, PriorityCol, NewGrid, NewValue, NewRow, NewCol, PriorityCol) :-
    length(Positions, Count),
    NewValue is Num * (2 ^ (Count - 1)),
    Positions = [[Row, Col]|_],
    NewRow = Row,
    NewCol = Col,
    clear_positions(Grid, Positions, NumCols, TempGrid),
    index(Grid, NewRow, NewCol, NumCols, NewIndex),
    replace_at(TempGrid, NewIndex, NewValue, NewGrid).

process_pattern(Grid, t_shape(Num, Positions), NumCols, PriorityCol, NewGrid, NewValue, NewRow, NewCol, PriorityCol) :-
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

% process_elimination_and_combinations(+Grid, +NumCols, +PriorityCol, -Effects, -ComboCount)
process_elimination_and_combinations(Grid, NumCols, PriorityCol, Effects, ComboCount) :-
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
        process_combinations_with_gravity(GridAfterGravity, NumCols, PriorityCol, NewCombinationEffects, NewComboCount),
        
        (   NewCombinationEffects = [] ->
            % No hay nuevas combinaciones
            Effects = [EliminationEffect, GravityEffect],
            ComboCount = 0
        ;   % Hay nuevas combinaciones, obtener la grilla final y continuar recursivamente
            last_grid_from_effects(NewCombinationEffects, FinalGridAfterNewCombinations),
            process_elimination_and_combinations(FinalGridAfterNewCombinations, NumCols, PriorityCol, MoreEliminationEffects, MoreComboCount),
            
            % Combinar todos los efectos y sumar combos
            append([EliminationEffect, GravityEffect], NewCombinationEffects, TempEffects),
            append(TempEffects, MoreEliminationEffects, Effects),
            ComboCount is NewComboCount + MoreComboCount
        )
    ).

% generate_hints(+Grid, +Block, +NumCols, -Hints)
% Genera hints para todas las columnas posibles
generate_hints(Grid, Block, NumCols, Hints) :-
    findall(Hint, generate_hint_for_column(Grid, Block, NumCols, Hint), Hints).

% generate_hint_for_column(+Grid, +Block, +NumCols, -Hint)
% Genera un hint para una columna específica
generate_hint_for_column(Grid, Block, NumCols, hint(Column, HintInfo)) :-
    between(1, NumCols, Column),
    can_insert_in_column(Grid, Column, NumCols),
    calculate_hint_info(Grid, Block, Column, NumCols, HintInfo).

% can_insert_in_column(+Grid, +Column, +NumCols)
can_insert_in_column(Grid, Column, NumCols) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    can_insert_in_column_aux(Grid, Column, NumCols, NumRows, 1).

% can_insert_in_column_aux(+Grid, +Column, +NumCols, +NumRows, +Row)
% Verifica si hay espacio libre en la columna desde la fila Row hacia abajo
can_insert_in_column_aux(Grid, Column, NumCols, NumRows, Row) :-
    Row =< NumRows,
    index(Grid, Row, Column, NumCols, Index),
    nth0(Index, Grid, '-'),
    !.  % Si encontró un espacio libre, corta la búsqueda

can_insert_in_column_aux(Grid, Column, NumCols, NumRows, Row) :-
    Row < NumRows,
    Row1 is Row + 1,
    can_insert_in_column_aux(Grid, Column, NumCols, NumRows, Row1).

% calculate_hint_info(+Grid, +Block, +Column, +NumCols, -HintInfo)
% Calcula la información del hint para una columna específica
calculate_hint_info(Grid, Block, Column, NumCols, HintInfo) :-
    % Simular el disparo completo
    shoot(Block, Column, Grid, NumCols, Effects, ComboCount),
    
    % Extraer información relevante de los efectos
    extract_hint_from_effects(Effects, ComboCount, Block, HintInfo).

% extract_hint_from_effects(+Effects, +ComboCount, +InitialBlock, -HintInfo)
% Extrae la información relevante para mostrar en el hint
extract_hint_from_effects(Effects, ComboCount, InitialBlock, HintInfo) :-
    % Obtener el bloque resultante más alto
    get_highest_resulting_block(Effects, InitialBlock, HighestBlock),
    
    % Obtener bloques eliminados si los hay
    get_eliminated_blocks_from_effects(Effects, EliminatedBlocks),
    
    % Crear la información del hint
    create_hint_info(HighestBlock, ComboCount, EliminatedBlocks, HintInfo).

% get_highest_resulting_block(+Effects, +InitialBlock, -HighestBlock)
% Encuentra el bloque de mayor valor generado en los efectos
get_highest_resulting_block([], InitialBlock, InitialBlock).
get_highest_resulting_block([effect(_, Actions)|RestEffects], CurrentMax, HighestBlock) :-
    get_max_new_block(Actions, CurrentMax, NewMax),
    get_highest_resulting_block(RestEffects, NewMax, HighestBlock).

% get_max_new_block(+Actions, +CurrentMax, -NewMax)
% Encuentra el bloque máximo en las acciones de un efecto
get_max_new_block([], Max, Max).
get_max_new_block([newBlock(Value)|RestActions], CurrentMax, NewMax) :-
    (   Value > CurrentMax -> 
        get_max_new_block(RestActions, Value, NewMax)
    ;   get_max_new_block(RestActions, CurrentMax, NewMax)
    ).
get_max_new_block([_|RestActions], CurrentMax, NewMax) :-
    get_max_new_block(RestActions, CurrentMax, NewMax).

% get_eliminated_blocks_from_effects(+Effects, -EliminatedBlocks)
% Extrae todos los bloques eliminados de los efectos
get_eliminated_blocks_from_effects(Effects, EliminatedBlocks) :-
    findall(Blocks, 
            (member(effect(_, Actions), Effects),
             member(eliminatedBlocks(Blocks), Actions)),
            EliminatedBlocksLists),
    flatten(EliminatedBlocksLists, AllEliminated),
    sort(AllEliminated, EliminatedBlocks).

% create_hint_info(+HighestBlock, +ComboCount, +EliminatedBlocks, -HintInfo)
% Crea la estructura de información del hint
create_hint_info(HighestBlock, ComboCount, EliminatedBlocks, HintInfo) :-
    HintInfo = hint_info(HighestBlock, ComboCount, EliminatedBlocks).

% Predicado auxiliar para obtener hints de manera más eficiente
% get_quick_hint(+Grid, +Block, +Column, +NumCols, -QuickHint)
% Versión más rápida que solo calcula información básica
get_quick_hint(Grid, Block, Column, NumCols, QuickHint) :-
    can_insert_in_column(Grid, Column, NumCols),
    
    % Insertar el bloque y ver combinaciones inmediatas
    insert_number(Grid, Column, NumCols, Block, GridAfterInsert, _),
    find_all_valid_patterns(GridAfterInsert, NumCols, Patterns),
    
    (   Patterns = [] ->
        % No hay combinaciones inmediatas
        QuickHint = quick_hint(Column, Block, 0, [])
    ;   % Hay combinaciones, calcular valor resultante
        length(Patterns, ComboCount),
        calculate_immediate_result(Patterns, Block, ResultValue),
        QuickHint = quick_hint(Column, ResultValue, ComboCount, Patterns)
    ).

% calculate_immediate_result(+Patterns, +BaseValue, -ResultValue)
% Calcula el valor resultante de las combinaciones inmediatas
calculate_immediate_result([], BaseValue, BaseValue).
calculate_immediate_result([Pattern|_], BaseValue, ResultValue) :-
    get_pattern_positions(Pattern, Positions),
    length(Positions, Count),
    ResultValue is BaseValue * (2 ^ (Count - 1)).

% generate_all_hints_quick(+Grid, +Block, +NumCols, -QuickHints)
% Genera hints rápidos para todas las columnas
generate_all_hints_quick(Grid, Block, NumCols, QuickHints) :-
    findall(Hint, get_quick_hint(Grid, Block, NumCols, Hint), QuickHints).

% Predicado para verificar si una jugada es óptima
% is_optimal_move(+Grid, +Block, +Column, +NumCols)
% Determina si una jugada es la mejor opción disponible
is_optimal_move(Grid, Block, Column, NumCols) :-
    generate_hints(Grid, Block, NumCols, AllHints),
    member(hint(Column, hint_info(HighestBlock, ComboCount, _)), AllHints),
    
    % Verificar que no hay mejor opción
    \+ (member(hint(_, hint_info(BetterBlock, BetterCombo, _)), AllHints),
        (BetterBlock > HighestBlock ; 
         (BetterBlock = HighestBlock, BetterCombo > ComboCount))).

% Predicado para obtener la mejor jugada recomendada
% get_best_move(+Grid, +Block, +NumCols, -BestColumn, -BestHint)
get_best_move(Grid, Block, NumCols, BestColumn, BestHint) :-
    generate_hints(Grid, Block, NumCols, AllHints),
    AllHints \= [],
    find_best_hint(AllHints, BestColumn, BestHint).

% find_best_hint(+Hints, -BestColumn, -BestHint)
% Encuentra el mejor hint basado en criterios de optimización
find_best_hint([hint(Column, HintInfo)|RestHints], BestColumn, BestHint) :-
    find_best_hint_aux(RestHints, Column, HintInfo, BestColumn, BestHint).

% find_best_hint_aux(+Hints, +CurrentBestCol, +CurrentBestHint, -BestColumn, -BestHint)
find_best_hint_aux([], BestColumn, BestHint, BestColumn, BestHint).
find_best_hint_aux([hint(Column, HintInfo)|RestHints], CurrentBestCol, CurrentBestHint, BestColumn, BestHint) :-
    (   is_better_hint(HintInfo, CurrentBestHint) ->
        find_best_hint_aux(RestHints, Column, HintInfo, BestColumn, BestHint)
    ;   find_best_hint_aux(RestHints, CurrentBestCol, CurrentBestHint, BestColumn, BestHint)
    ).

% is_better_hint(+HintInfo1, +HintInfo2)
% Determina si un hint es mejor que otro
is_better_hint(hint_info(Block1, Combo1, Elim1), hint_info(Block2, Combo2, Elim2)) :-
    % Prioridad: Mayor bloque resultante, luego mayor combo, luego más eliminaciones
    (   Block1 > Block2 -> true
    ;   Block1 = Block2, Combo1 > Combo2 -> true
    ;   Block1 = Block2, Combo1 = Combo2, length(Elim1, Len1), length(Elim2, Len2), Len1 > Len2
    ).

