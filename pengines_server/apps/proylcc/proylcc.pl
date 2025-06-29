:- module(proylcc, 
	[  
		randomBlock/2,
		shoot/6,
		generate_hints/4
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


%shoot(+Block, +Column, +Grid, +NumOfColumns, -Effects, -ComboCount). 

shoot(Number, ColumnIndex, Grid, NumCols, Effects, ComboCount) :-
    % Capturar el rango ANTES del disparo
    maxBlock(Grid, OldMax),
    allowed_range(OldMax, OldRange),
    
    % Proceso normal de disparo
    insert_number(Grid, ColumnIndex, NumCols, Number, GridAfterInsert, _),
    EffectsStep1 = effect(GridAfterInsert, []),
    process_combinations_with_gravity(GridAfterInsert, NumCols, ColumnIndex, CombinationEffects, CombinationCombo),
    last_grid_from_effects([EffectsStep1|CombinationEffects], FinalGrid),
    
    % Proceso normal de eliminaciones (sin cambios)
    process_elimination_and_combinations(FinalGrid, NumCols, ColumnIndex, EliminationEffects, EliminationCombo),
    
    % Obtener la grilla final después de todas las eliminaciones
    (   EliminationEffects = [] ->
        FinalGridAfterEliminations = FinalGrid
    ;   last_grid_from_effects(EliminationEffects, FinalGridAfterEliminations)
    ),
    
    % Detectar cambios en el rango DESPUÉS de las eliminaciones
    maxBlock(FinalGridAfterEliminations, NewMax),
    allowed_range(NewMax, NewRange),
    detect_range_changes_and_create_notifications(OldRange, NewRange, EliminationEffects, FinalEliminationEffects),
    
    % Combinar todos los efectos
    ComboCount is CombinationCombo + EliminationCombo,
    append([EffectsStep1], CombinationEffects, TempEffects),
    append(TempEffects, FinalEliminationEffects, Effects).

% inserta el numero en la grilla
insert_number(Grid, Column, NumCols, Num, NewGrid, RowIndex) :-
    find_insert_row(Grid, Column, NumCols, 1, RowIndex),
    index(Grid, RowIndex, Column, NumCols, Index),
    replace_at(Grid, Index, Num, NewGrid).


%encuentra en que fila tiene que insertar
find_insert_row(Grid, Column, NumCols, Row, Row) :-
    index(Grid, Row, Column, NumCols, Index),
    nth0(Index, Grid, '-'), !.

%encuentra en que fila tiene que insertar(igual que en el metodo de arriba)
find_insert_row(Grid, Column, NumCols, Row, ResultRow) :-
    Row1 is Row + 1,
    find_insert_row(Grid, Column, NumCols, Row1, ResultRow).

% aplica gravedad hacia arriba
apply_upward_gravity(Grid, NumCols, NewGrid) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    apply_gravity_all_columns(Grid, NumCols, NumRows, 1, NewGrid).

% aplica gravedad a todas las columnas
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
%% Filtra patrones que se superponen con posiciones ya usadas
exclude_overlapping([], _, []).
exclude_overlapping([Pattern|Rest], UsedPositions, FilteredPatterns) :-
    get_pattern_positions(Pattern, Positions),
    (   positions_overlap(Positions, UsedPositions) ->
        exclude_overlapping(Rest, UsedPositions, FilteredPatterns)
    ;   FilteredPatterns = [Pattern|RestFiltered],
        exclude_overlapping(Rest, UsedPositions, RestFiltered)
    ).

% process_all_patterns_simultaneously(+Grid, +Patterns, +NumCols, +PriorityCol, -NewGrid, -TotalNewValue, -NewPriorityCol)
% procesa todos los patrones de la grilla simultaneamente
process_all_patterns_simultaneously(Grid, Patterns, NumCols, PriorityCol, NewGrid, TotalNewValue, NewPriorityCol) :-
    process_patterns_list(Grid, Patterns, NumCols, PriorityCol, NewGrid, 0, TotalNewValue, NewPriorityCol).

% process_patterns_list(+Grid, +Patterns, +NumCols, +PriorityCol, -NewGrid, +AccValue, -TotalValue, -NewPriorityCol)
% procesa la lista de patrones recursivamente
process_patterns_list(Grid, [], _, PriorityCol, Grid, TotalValue, TotalValue, PriorityCol).
process_patterns_list(Grid, [Pattern|RestPatterns], NumCols, PriorityCol, FinalGrid, AccValue, TotalValue, FinalPriorityCol) :-
    process_pattern(Grid, Pattern, NumCols, PriorityCol, TempGrid, NewValue, _, _, UpdatedPriorityCol),
    NewAccValue is AccValue + NewValue,
    process_patterns_list(TempGrid, RestPatterns, NumCols, UpdatedPriorityCol, FinalGrid, NewAccValue, TotalValue, FinalPriorityCol).

%find_horizontal_line(+Grid, +Row, +Col, +NumCols, +Num, -Pattern)
% encuentra una linea horizontal de bloques iguales
find_horizontal_line(Grid, Row, Col, NumCols, Num, horizontal_line(Num, Positions)) :-
    find_horizontal_extent(Grid, Row, Col, NumCols, Num, LeftCol, RightCol),
    Length is RightCol - LeftCol + 1,
    Length >= 2,
    findall([Row, C], between(LeftCol, RightCol, C), Positions).

%find_horizontal_extent(+Grid, +Row, +Col, +NumCols, +Num, -LeftCol, -RightCol)
%encuentra la longitud horizontal deuna linea de bloques iguales
find_horizontal_extent(Grid, Row, Col, NumCols, Num, LeftCol, RightCol) :-
    find_leftmost(Grid, Row, Col, NumCols, Num, LeftCol),
    find_rightmost(Grid, Row, Col, NumCols, Num, RightCol).

%find_leftmost(+Grid, +Row, +Col, +NumCols, +Num, -LeftCol)
% Encuentra la columna más a la izquierda de una secuencia horizontal
find_leftmost(Grid, Row, Col, NumCols, Num, LeftCol) :-
    Col1 is Col - 1,
    Col1 >= 1,
    index(Grid, Row, Col1, NumCols, Index),
    nth0(Index, Grid, Num),
    !,
    find_leftmost(Grid, Row, Col1, NumCols, Num, LeftCol).
find_leftmost(_, _, Col, _, _, Col).

%find_rightmost(+Grid, +Row, +Col, +NumCols, +Num, -RightCol)
%encuentra la columna mas a la derecha de una secuencia horizontal
find_rightmost(Grid, Row, Col, NumCols, Num, RightCol) :-
    Col1 is Col + 1,
    Col1 =< NumCols,
    index(Grid, Row, Col1, NumCols, Index),
    nth0(Index, Grid, Num),
    !,
    find_rightmost(Grid, Row, Col1, NumCols, Num, RightCol).
find_rightmost(_, _, Col, _, _, Col).

%find_vertical_line(+Grid, +Row, +Col, +NumCols, +Num, -Pattern)
% Encuentra una línea vertical de bloques iguales 
find_vertical_line(Grid, Row, Col, NumCols, Num, vertical_line(Num, Positions)) :-
    find_vertical_extent(Grid, Row, Col, NumCols, Num, TopRow, BottomRow),
    Length is BottomRow - TopRow + 1,
    Length >= 2,
    findall([R, Col], between(TopRow, BottomRow, R), Positions).

%find_vertical_extent(+Grid, +Row, +Col, +NumCols, +Num, -TopRow, -BottomRow)
% Determina el rango vertical completo de una línea de bloques iguales
find_vertical_extent(Grid, Row, Col, NumCols, Num, TopRow, BottomRow) :-
    find_topmost(Grid, Row, Col, NumCols, Num, TopRow),
    find_bottommost(Grid, Row, Col, NumCols, Num, BottomRow).

%find_topmost(+Grid, +Row, +Col, +NumCols, +Num, -TopRow)
% Encuentra la fila más arriba de una secuencia vertical
find_topmost(Grid, Row, Col, NumCols, Num, TopRow) :-
    Row1 is Row - 1,
    Row1 >= 1,
    index(Grid, Row1, Col, NumCols, Index),
    nth0(Index, Grid, Num),
    !,
    find_topmost(Grid, Row1, Col, NumCols, Num, TopRow).
find_topmost(_, Row, _, _, _, Row).

%find_bottommost(+Grid, +Row, +Col, +NumCols, +Num, -BottomRow)
% Encuentra la fila más abajo de una secuencia vertical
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
%encuentra patrones en forma de L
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
%encuentra patrones con forma de T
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
% chequea si una posicion especifica contiene el numero esperado
check_position(Grid, Row, Col, NumCols, Num) :-
    Row >= 1, Col >= 1, Col =< NumCols,
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    Row =< NumRows,
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Num).

%process_pattern(+Grid, +Pattern, +NumCols, +PriorityCol, -NewGrid, -NewValue, -NewRow, -NewCol, -UpdatedPriorityCol)
%procesa una linea horizontal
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

% Procesa una línea vertical: combina bloques en línea vertical, coloca el resultado en el centro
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


% Procesa una forma L: combina 3 bloques en L, coloca el resultado en la primera posición
process_pattern(Grid, l_shape(Num, Positions), NumCols, PriorityCol, NewGrid, NewValue, NewRow, NewCol, PriorityCol) :-
    length(Positions, Count),
    NewValue is Num * (2 ^ (Count - 1)),
    Positions = [[Row, Col]|_],
    NewRow = Row,
    NewCol = Col,
    clear_positions(Grid, Positions, NumCols, TempGrid),
    index(Grid, NewRow, NewCol, NumCols, NewIndex),
    replace_at(TempGrid, NewIndex, NewValue, NewGrid).


% Procesa una forma T: combina 4 bloques en T, coloca el resultado en la primera posición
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
%limpia las posiciones de la grila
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

% last_grid_from_effects(+Effects, -LastGrid), Extrae la grilla del último efecto
last_grid_from_effects([effect(Grid, _)], Grid) :- !.
last_grid_from_effects([_|Rest], LastGrid) :-
    last_grid_from_effects(Rest, LastGrid).

% eliminate_outdated_blocks(+Grid, +NumCols, -NewGrid, -EliminatedBlocks), Elimina bloques que son menores al primer elemento del allowed_range actual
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
% reemplaza los bloques eliminados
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
        Effects = [],
        ComboCount = 0
    ;   
        apply_upward_gravity(GridAfterElimination, NumCols, GridAfterGravity),
        EliminationEffect = effect(GridAfterElimination, [eliminatedBlocks(EliminatedBlocks)]),
        GravityEffect = effect(GridAfterGravity, []),
        
        % Verificar si hay nuevas combinaciones después de la gravedad con combo
        process_combinations_with_gravity(GridAfterGravity, NumCols, PriorityCol, NewCombinationEffects, NewComboCount),
        
        (   NewCombinationEffects = [] ->
            Effects = [EliminationEffect, GravityEffect],
            ComboCount = 0
        ;   
            last_grid_from_effects(NewCombinationEffects, FinalGridAfterNewCombinations),
            process_elimination_and_combinations(FinalGridAfterNewCombinations, NumCols, PriorityCol, MoreEliminationEffects, MoreComboCount),
            append([EliminationEffect, GravityEffect], NewCombinationEffects, TempEffects),
            append(TempEffects, MoreEliminationEffects, Effects),
            ComboCount is NewComboCount + MoreComboCount
        )
    ).

% generate_hints(+Grid, +Block, +NumCols, -Hints), Genera hints para todas las columnas analizando el resultado de disparar Block en cada una
generate_hints(Grid, Block, NumCols, Hints) :-
    findall(hint(Column, hint_info(HighestBlock, ComboCount, EliminatedBlocks)), 
            (between(1, NumCols, Column), 
             analyze_column_shot(Grid, Block, Column, NumCols, HighestBlock, ComboCount, EliminatedBlocks)), 
            AllHints),
    % Asegurar que tenemos hints para todas las columnas
    ensure_all_columns_have_hints(1, NumCols, Block, AllHints, Hints).

% analyze_column_shot(+Grid, +Block, +Column, +NumCols, -HighestBlock, -ComboCount, -EliminatedBlocks), Analiza el resultado de disparar Block en Column
analyze_column_shot(Grid, Block, Column, NumCols, HighestBlock, ComboCount, EliminatedBlocks) :-
    % Intentar el disparo y capturar cualquier error
    (   catch(
            shoot(Block, Column, Grid, NumCols, Effects, ComboCount),
            Error,
            (   % Si hay error
                format('Error en columna ~w: ~w~n', [Column, Error]),
                fail
            )
        ) ->
        % Si el disparo tuvo éxito, extraer información
        (   extract_highest_block_from_effects(Effects, ExtractedHighest) ->
            HighestBlock = ExtractedHighest
        ;   HighestBlock = Block
        ),
        (   extract_eliminated_blocks_from_effects(Effects, ExtractedEliminated) ->
            EliminatedBlocks = ExtractedEliminated
        ;   EliminatedBlocks = []
        )
    ;   
        HighestBlock = Block,
        ComboCount = 0,
        EliminatedBlocks = []
    ).

% ensure_all_columns_have_hints(+Column, +NumCols, +Block, +CurrentHints, -FinalHints), Asegura que todas las columnas tengan un hint
ensure_all_columns_have_hints(Column, NumCols, _, Hints, Hints) :-
    Column > NumCols, !.
ensure_all_columns_have_hints(Column, NumCols, Block, CurrentHints, FinalHints) :-
    Column =< NumCols,
    (   member(hint(Column, _), CurrentHints) ->
        % Esta columna ya tiene hint
        NextColumn is Column + 1,
        ensure_all_columns_have_hints(NextColumn, NumCols, Block, CurrentHints, FinalHints)
    ;   % Esta columna no tiene hint, agregar uno por defecto
        DefaultHint = hint(Column, hint_info(Block, 0, [])),
        NextColumn is Column + 1,
        ensure_all_columns_have_hints(NextColumn, NumCols, Block, [DefaultHint|CurrentHints], FinalHints)
    ).

% extract_highest_block_from_effects(+Effects, -HighestBlock), Extrae el bloque mas alto creado de todos los efectos
extract_highest_block_from_effects([], 0).
extract_highest_block_from_effects([effect(_, Actions)|RestEffects], HighestBlock) :-
    extract_highest_from_actions(Actions, ActionHighest),
    extract_highest_block_from_effects(RestEffects, RestHighest),
    HighestBlock is max(ActionHighest, RestHighest).

% extract_highest_from_actions(+Actions, -Highest), Extrae el valor mas alto de las acciones newBlock
extract_highest_from_actions([], 0).
extract_highest_from_actions([newBlock(Value)|Rest], Highest) :-
    extract_highest_from_actions(Rest, RestHighest),
    Highest is max(Value, RestHighest).
extract_highest_from_actions([_|Rest], Highest) :-
    extract_highest_from_actions(Rest, Highest).

% extract_eliminated_blocks_from_effects(+Effects, -AllEliminated), Extrae todos los bloques eliminados de todos los efectos
extract_eliminated_blocks_from_effects([], []).
extract_eliminated_blocks_from_effects([effect(_, Actions)|RestEffects], AllEliminated) :-
    extract_eliminated_from_actions(Actions, ActionEliminated),
    extract_eliminated_blocks_from_effects(RestEffects, RestEliminated),
    append(ActionEliminated, RestEliminated, AllEliminated).

% extract_eliminated_from_actions(+Actions, -Eliminated) , Extrae los bloques eliminados de las acciones eliminatedBlocks
extract_eliminated_from_actions([], []).
extract_eliminated_from_actions([eliminatedBlocks(Blocks)|Rest], AllEliminated) :-
    extract_eliminated_from_actions(Rest, RestEliminated),
    append(Blocks, RestEliminated, AllEliminated).
extract_eliminated_from_actions([_|Rest], Eliminated) :-
    extract_eliminated_from_actions(Rest, Eliminated).

% Detectar cambios de rango y crear notificaciones si es necesario
% detect_range_changes_and_create_notifications(+OldRange, +NewRange, +EliminationEffects, -FinalEffects)
detect_range_changes_and_create_notifications(OldRange, NewRange, EliminationEffects, FinalEffects) :-
    % Verificar si hubo cambios en el rango
    (   ranges_are_different(OldRange, NewRange) ->
        % Hubo cambios, determinar qué bloque se eliminó y cuál se añadió
        find_removed_block(OldRange, NewRange, RemovedBlock),
        find_added_block(OldRange, NewRange, AddedBlock),
        
        % Añadir notificaciones a los efectos existentes
        add_range_notifications_to_effects(EliminationEffects, RemovedBlock, AddedBlock, FinalEffects)
    ;   
        % No hubo cambios, mantener efectos originales
        FinalEffects = EliminationEffects
    ).

% Verificar si dos rangos son diferentes
% ranges_are_different(+Range1, +Range2)
ranges_are_different(Range1, Range2) :-
    \+ (length(Range1, Len1), length(Range2, Len2), Len1 = Len2,
        forall(member(X, Range1), member(X, Range2)),
        forall(member(Y, Range2), member(Y, Range1))).

% Encontrar el bloque que fue removido del rango
% find_removed_block(+OldRange, +NewRange, -RemovedBlock)
find_removed_block(OldRange, NewRange, RemovedBlock) :-
    member(RemovedBlock, OldRange),
    \+ member(RemovedBlock, NewRange),
    !.
find_removed_block(_, _, none).

% Encontrar el bloque que fue añadido al rango
% find_added_block(+OldRange, +NewRange, -AddedBlock)
find_added_block(OldRange, NewRange, AddedBlock) :-
    member(AddedBlock, NewRange),
    \+ member(AddedBlock, OldRange),
    !.
find_added_block(_, _, none).

% Añadir notificaciones de cambio de rango a los efectos existentes
% add_range_notifications_to_effects(+EliminationEffects, +RemovedBlock, +AddedBlock, -FinalEffects)
add_range_notifications_to_effects([], RemovedBlock, AddedBlock, [NotificationEffect]) :-
    % Si no hay efectos de eliminación, crear un efecto solo con notificaciones
    create_range_notification_actions(RemovedBlock, AddedBlock, Actions),
    (   Actions = [] ->
        NotificationEffect = effect([], [])  % Efecto vacío si no hay notificaciones
    ;   NotificationEffect = effect([], Actions)
    ).

add_range_notifications_to_effects([LastEffect|RestEffects], RemovedBlock, AddedBlock, FinalEffects) :-
    RestEffects = [],  % Es el último efecto
    !,
    % Añadir notificaciones al último efecto
    LastEffect = effect(Grid, ExistingActions),
    create_range_notification_actions(RemovedBlock, AddedBlock, NewActions),
    append(ExistingActions, NewActions, AllActions),
    ModifiedLastEffect = effect(Grid, AllActions),
    append(RestEffects, [ModifiedLastEffect], FinalEffects).

add_range_notifications_to_effects([Effect|RestEffects], RemovedBlock, AddedBlock, [Effect|FinalRestEffects]) :-
    % No es el último efecto, continuar recursivamente
    add_range_notifications_to_effects(RestEffects, RemovedBlock, AddedBlock, FinalRestEffects).

% Crear acciones de notificación para cambios de rango
% create_range_notification_actions(+RemovedBlock, +AddedBlock, -Actions)
create_range_notification_actions(RemovedBlock, AddedBlock, Actions) :-
    (   RemovedBlock \= none ->
        RemovedAction = [blockRemoved(RemovedBlock)]
    ;   RemovedAction = []
    ),
    (   AddedBlock \= none ->
        AddedAction = [blockAdded(AddedBlock)]
    ;   AddedAction = []
    ),
    append(RemovedAction, AddedAction, Actions).