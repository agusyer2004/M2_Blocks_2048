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

elimination_threshold(1024, 2) :- !.
elimination_threshold(2048, 4) :- !.
elimination_threshold(4096, 8) :- !.
elimination_threshold(8192, 8) :- !.
elimination_threshold(16384, 16) :- !.

% elimination_threshold(+MaxBlock, -BlockToEliminate)
elimination_threshold(MaxBlock, BlockToEliminate) :-
    MaxBlock >= 16384, !,
    BlockToEliminate is MaxBlock // 1024.


elimination_threshold(_, 0).

%maxBlock(+Grid, -Max)
maxBlock(List, Max) :-
    exclude(=( - ), List, OnlyNumbers),
    ( OnlyNumbers = [] -> Max = 0
    ; max_list(OnlyNumbers, Max)
    ).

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
    
    % Proceso normal de eliminaciones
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
find_insert_row(Grid, Column, NumCols, Row, ResultRow) :-
    Row1 is Row + 1,
    find_insert_row(Grid, Column, NumCols, Row1, ResultRow).

% aplica gravedad hacia arriba - Versión optimizada
apply_upward_gravity(Grid, NumCols, NewGrid) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    apply_gravity_all_columns(Grid, NumCols, NumRows, 1, NewGrid).

apply_gravity_all_columns(Grid, NumCols, _, Col, Grid) :-
    Col > NumCols, !.
apply_gravity_all_columns(Grid, NumCols, NumRows, Col, NewGrid) :-
    Col =< NumCols,
    apply_gravity_column(Grid, NumCols, NumRows, Col, TempGrid),
    NextCol is Col + 1,
    apply_gravity_all_columns(TempGrid, NumCols, NumRows, NextCol, NewGrid).

% apply_gravity_column simplificado
apply_gravity_column(Grid, NumCols, NumRows, Col, NewGrid) :-
    findall(Value, (between(1, NumRows, Row),
                   index(Grid, Row, Col, NumCols, Index),
                   nth0(Index, Grid, Value)), ColumnValues),
    exclude(=('-'), ColumnValues, NonEmptyValues),
    length(NonEmptyValues, NumNonEmpty),
    NumEmpty is NumRows - NumNonEmpty,
    length(EmptyList, NumEmpty),
    maplist(=('-'), EmptyList),
    append(NonEmptyValues, EmptyList, NewColumnValues),
    place_column_values(Grid, NumCols, Col, 1, NewColumnValues, NewGrid).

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
    length(Patterns, CurrentCombo),
    
    process_all_patterns_simultaneously(Grid, Patterns, NumCols, PriorityCol, GridAfterPatterns, TotalNewValue, UpdatedPriorityCol),
    apply_upward_gravity(GridAfterPatterns, NumCols, GridAfterGravity),
    
    % Solo crear efecto de gravedad si realmente cambió algo
    (   GridAfterPatterns == GridAfterGravity ->
        CombinationEffect = effect(GridAfterGravity, [newBlock(TotalNewValue), combo(CurrentCombo)]),
        process_combinations_with_gravity(GridAfterGravity, NumCols, UpdatedPriorityCol, RestEffects, RestCombo),
        Effects = [CombinationEffect | RestEffects],
        ComboCount is CurrentCombo + RestCombo
    ;   
        CombinationEffect = effect(GridAfterPatterns, [newBlock(TotalNewValue), combo(CurrentCombo)]),
        GravityEffect = effect(GridAfterGravity, []),
        process_combinations_with_gravity(GridAfterGravity, NumCols, UpdatedPriorityCol, RestEffects, RestCombo),
        Effects = [CombinationEffect, GravityEffect | RestEffects],
        ComboCount is CurrentCombo + RestCombo
    ).
process_combinations_with_gravity(_, _, _, [], 0).

% find_all_valid_patterns simplificado
find_all_valid_patterns(Grid, NumCols, ValidPatterns) :-
    findall(Pattern, find_pattern(Grid, NumCols, Pattern), AllPatterns),
    remove_duplicates_by_positions(AllPatterns, UniquePatterns),
    remove_overlapping_patterns_by_priority(UniquePatterns, ValidPatterns).

% find_pattern unificado
find_pattern(Grid, NumCols, Pattern) :-
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    between(1, NumRows, Row),
    between(1, NumCols, Col),
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Num),
    Num \= '-',
    pattern_type(Grid, Row, Col, NumCols, Num, Pattern).

% Tipos de patrones unificados
pattern_type(Grid, Row, Col, NumCols, Num, t_shape(Num, Positions)) :-
    t_shape_config(Config),
    check_t_pattern(Grid, Row, Col, NumCols, Num, Config, Positions).

pattern_type(Grid, Row, Col, NumCols, Num, l_shape(Num, Positions)) :-
    l_shape_config(Config),
    check_l_pattern(Grid, Row, Col, NumCols, Num, Config, Positions).

pattern_type(Grid, Row, Col, NumCols, Num, vertical_line(Num, Positions)) :-
    find_line_extent(Grid, Row, Col, NumCols, Num, vertical, StartPos, EndPos),
    Length is EndPos - StartPos + 1,
    Length >= 2,
    findall([R, Col], between(StartPos, EndPos, R), Positions).

pattern_type(Grid, Row, Col, NumCols, Num, horizontal_line(Num, Positions)) :-
    find_line_extent(Grid, Row, Col, NumCols, Num, horizontal, StartPos, EndPos),
    Length is EndPos - StartPos + 1,
    Length >= 2,
    findall([Row, C], between(StartPos, EndPos, C), Positions).

% Configuraciones de formas T y L
t_shape_config([[0, -1], [0, 1], [-1, 0]]).  % T con base arriba
t_shape_config([[0, -1], [0, 1], [1, 0]]).   % T con base abajo
t_shape_config([[-1, 0], [1, 0], [0, -1]]).  % T con base izquierda
t_shape_config([[-1, 0], [1, 0], [0, 1]]).   % T con base derecha

l_shape_config([[0, 1], [1, 0]]).   % L hacia derecha y abajo
l_shape_config([[0, -1], [1, 0]]).  % L hacia izquierda y abajo
l_shape_config([[0, 1], [-1, 0]]).  % L hacia derecha y arriba
l_shape_config([[0, -1], [-1, 0]]). % L hacia izquierda y arriba

% Verificadores de patrones unificados
check_t_pattern(Grid, Row, Col, NumCols, Num, Config, Positions) :-
    forall(member([DR, DC], Config), 
           (NewRow is Row + DR, NewCol is Col + DC, 
            check_position(Grid, NewRow, NewCol, NumCols, Num))),
    findall([NewRow, NewCol], (member([DR, DC], Config), NewRow is Row + DR, NewCol is Col + DC), RelativePositions),
    append([[Row, Col]], RelativePositions, Positions).

check_l_pattern(Grid, Row, Col, NumCols, Num, Config, Positions) :-
    forall(member([DR, DC], Config), 
           (NewRow is Row + DR, NewCol is Col + DC, 
            check_position(Grid, NewRow, NewCol, NumCols, Num))),
    findall([NewRow, NewCol], (member([DR, DC], Config), NewRow is Row + DR, NewCol is Col + DC), RelativePositions),
    append([[Row, Col]], RelativePositions, Positions).

check_relative_position(Grid, Row, Col, NumCols, Num, [DR, DC]) :-
    NewRow is Row + DR,
    NewCol is Col + DC,
    check_position(Grid, NewRow, NewCol, NumCols, Num).

% find_line_extent unificado para líneas horizontales y verticales
find_line_extent(Grid, Row, Col, NumCols, Num, Direction, Start, End) :-
    find_extent(Grid, Row, Col, NumCols, Num, Direction, backward, Start),
    find_extent(Grid, Row, Col, NumCols, Num, Direction, forward, End).

% find_extent unificado
find_extent(Grid, Row, Col, NumCols, Num, vertical, backward, Start) :-
    find_extent_recursive(Grid, Row, Col, NumCols, Num, -1, 0, Start).
find_extent(Grid, Row, Col, NumCols, Num, vertical, forward, End) :-
    find_extent_recursive(Grid, Row, Col, NumCols, Num, 1, 0, End).
find_extent(Grid, Row, Col, NumCols, Num, horizontal, backward, Start) :-
    find_extent_recursive(Grid, Row, Col, NumCols, Num, 0, -1, Start).
find_extent(Grid, Row, Col, NumCols, Num, horizontal, forward, End) :-
    find_extent_recursive(Grid, Row, Col, NumCols, Num, 0, 1, End).

find_extent_recursive(Grid, Row, Col, NumCols, Num, DR, DC, Result) :-
    NextRow is Row + DR,
    NextCol is Col + DC,
    (   check_position(Grid, NextRow, NextCol, NumCols, Num) ->
        find_extent_recursive(Grid, NextRow, NextCol, NumCols, Num, DR, DC, Result)
    ;   (   DR =:= 0 -> Result = Col ; Result = Row )
    ).

%check_position(+Grid, +Row, +Col, +NumCols, +Num)
check_position(Grid, Row, Col, NumCols, Num) :-
    Row >= 1, Col >= 1, Col =< NumCols,
    length(Grid, GridLength),
    NumRows is GridLength // NumCols,
    Row =< NumRows,
    index(Grid, Row, Col, NumCols, Index),
    nth0(Index, Grid, Num).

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

% separate_patterns_by_type simplificado
separate_patterns_by_type([], [], [], [], []).
separate_patterns_by_type([Pattern|Rest], TPatterns, LPatterns, VPatterns, HPatterns) :-
    separate_patterns_by_type(Rest, RestT, RestL, RestV, RestH),
    (   Pattern = t_shape(_, _) -> 
        TPatterns = [Pattern|RestT], LPatterns = RestL, VPatterns = RestV, HPatterns = RestH
    ;   Pattern = l_shape(_, _) -> 
        TPatterns = RestT, LPatterns = [Pattern|RestL], VPatterns = RestV, HPatterns = RestH
    ;   Pattern = vertical_line(_, _) -> 
        TPatterns = RestT, LPatterns = RestL, VPatterns = [Pattern|RestV], HPatterns = RestH
    ;   Pattern = horizontal_line(_, _) -> 
        TPatterns = RestT, LPatterns = RestL, VPatterns = RestV, HPatterns = [Pattern|RestH]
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
    member(Pos, Positions2), !.

% get_pattern_positions(+Pattern, -Positions)
get_pattern_positions(horizontal_line(_, Positions), Positions).
get_pattern_positions(vertical_line(_, Positions), Positions).
get_pattern_positions(l_shape(_, Positions), Positions).
get_pattern_positions(t_shape(_, Positions), Positions).

% remove_duplicates_by_positions simplificado
remove_duplicates_by_positions([], []).
remove_duplicates_by_positions([Pattern|Rest], [Pattern|UniqueRest]) :-
    get_pattern_positions(Pattern, Positions),
    exclude(has_same_positions(Positions), Rest, FilteredRest),
    remove_duplicates_by_positions(FilteredRest, UniqueRest).

has_same_positions(Positions, Pattern) :-
    get_pattern_positions(Pattern, OtherPositions),
    same_positions_set(Positions, OtherPositions).

same_positions_set(Positions1, Positions2) :-
    length(Positions1, Len),
    length(Positions2, Len),
    forall(member(Pos, Positions1), member(Pos, Positions2)),
    forall(member(Pos, Positions2), member(Pos, Positions1)).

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

process_patterns_list(Grid, [], _, PriorityCol, Grid, TotalValue, TotalValue, PriorityCol).
process_patterns_list(Grid, [Pattern|RestPatterns], NumCols, PriorityCol, FinalGrid, AccValue, TotalValue, FinalPriorityCol) :-
    process_pattern(Grid, Pattern, NumCols, PriorityCol, TempGrid, NewValue, _, _, UpdatedPriorityCol),
    NewAccValue is AccValue + NewValue,
    process_patterns_list(TempGrid, RestPatterns, NumCols, UpdatedPriorityCol, FinalGrid, NewAccValue, TotalValue, FinalPriorityCol).

%process_pattern unificado
process_pattern(Grid, Pattern, NumCols, PriorityCol, NewGrid, NewValue, NewRow, NewCol, UpdatedPriorityCol) :-
    get_pattern_info(Pattern, Num, Positions),
    length(Positions, Count),
    NewValue is Num * (2 ^ (Count - 1)),
    calculate_new_position(Pattern, Positions, PriorityCol, NewRow, NewCol, UpdatedPriorityCol),
    clear_positions(Grid, Positions, NumCols, TempGrid),
    index(Grid, NewRow, NewCol, NumCols, NewIndex),
    replace_at(TempGrid, NewIndex, NewValue, NewGrid).

% get_pattern_info unificado
get_pattern_info(horizontal_line(Num, Positions), Num, Positions).
get_pattern_info(vertical_line(Num, Positions), Num, Positions).
get_pattern_info(l_shape(Num, Positions), Num, Positions).
get_pattern_info(t_shape(Num, Positions), Num, Positions).

% calculate_new_position unificado
calculate_new_position(horizontal_line(_, Positions), _, PriorityCol, Row, NewCol, PriorityCol) :-
    Positions = [[Row, FirstCol]|_],
    last(Positions, [_, LastCol]),
    (   PriorityCol >= FirstCol, PriorityCol =< LastCol ->
        NewCol = PriorityCol
    ;   NewCol is (FirstCol + LastCol) // 2
    ).

calculate_new_position(vertical_line(_, Positions), _, PriorityCol, NewRow, Col, PriorityCol) :-
    Positions = [[FirstRow, Col]|_],
    last(Positions, [LastRow, _]),
    NewRow is (FirstRow + LastRow) // 2.

calculate_new_position(l_shape(_, Positions), _, PriorityCol, Row, Col, PriorityCol) :-
    Positions = [[Row, Col]|_].

calculate_new_position(t_shape(_, Positions), _, PriorityCol, Row, Col, PriorityCol) :-
    Positions = [[Row, Col]|_].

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
last_grid_from_effects([effect(Grid, _)], Grid) :- !.
last_grid_from_effects([_|Rest], LastGrid) :-
    last_grid_from_effects(Rest, LastGrid).

% eliminate_outdated_blocks(+Grid, +NumCols, -NewGrid, -EliminatedBlocks) - VERSIÓN CORREGIDA
eliminate_outdated_blocks(Grid, _, NewGrid, EliminatedBlocks) :-
    maxBlock(Grid, MaxValue),
    elimination_threshold(MaxValue, BlockToEliminate),
    
    (   BlockToEliminate > 0 ->
        % Verificar si realmente hay bloques de ese valor para eliminar
        (   member(BlockToEliminate, Grid) ->
            EliminatedBlocks = [BlockToEliminate],
            replace_eliminated_blocks(Grid, EliminatedBlocks, NewGrid)
        ;   % No hay bloques de ese valor en la grilla
            EliminatedBlocks = [],
            NewGrid = Grid
        )
    ;   % No hemos alcanzado ningún hito de eliminación
        EliminatedBlocks = [],
        NewGrid = Grid
    ).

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
    eliminate_outdated_blocks(Grid, NumCols, GridAfterElimination, EliminatedBlocks),
    
    (   EliminatedBlocks = [] ->
        Effects = [effect(Grid, [])],
        ComboCount = 0
    ;   
        apply_upward_gravity(GridAfterElimination, NumCols, GridAfterGravity),
        EliminationEffect = effect(GridAfterElimination, [eliminatedBlocks(EliminatedBlocks)]),
        GravityEffect = effect(GridAfterGravity, []),
        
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

% generate_hints(+Grid, +Block, +NumCols, -Hints)
generate_hints(Grid, Block, NumCols, Hints) :-
    findall(hint(Column, hint_info(HighestBlock, ComboCount, EliminatedBlocks)), 
            (between(1, NumCols, Column), 
             analyze_column_shot(Grid, Block, Column, NumCols, HighestBlock, ComboCount, EliminatedBlocks)), 
            AllHints),
    ensure_all_columns_have_hints(1, NumCols, Block, AllHints, Hints).

% analyze_column_shot(+Grid, +Block, +Column, +NumCols, -HighestBlock, -ComboCount, -EliminatedBlocks)
analyze_column_shot(Grid, Block, Column, NumCols, HighestBlock, ComboCount, EliminatedBlocks) :-
    (   catch(
            shoot(Block, Column, Grid, NumCols, Effects, ComboCount),
            Error,
            (format('Error en columna ~w: ~w~n', [Column, Error]), fail)
        ) ->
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

% ensure_all_columns_have_hints(+Column, +NumCols, +Block, +CurrentHints, -FinalHints)
ensure_all_columns_have_hints(Column, NumCols, _, Hints, Hints) :-
    Column > NumCols, !.
ensure_all_columns_have_hints(Column, NumCols, Block, CurrentHints, FinalHints) :-
    Column =< NumCols,
    (   member(hint(Column, _), CurrentHints) ->
        NextColumn is Column + 1,
        ensure_all_columns_have_hints(NextColumn, NumCols, Block, CurrentHints, FinalHints)
    ;   
        DefaultHint = hint(Column, hint_info(Block, 0, [])),
        NextColumn is Column + 1,
        ensure_all_columns_have_hints(NextColumn, NumCols, Block, [DefaultHint|CurrentHints], FinalHints)
    ).

% extract_highest_block_from_effects(+Effects, -HighestBlock)
extract_highest_block_from_effects([], 0).
extract_highest_block_from_effects([effect(_, Actions)|RestEffects], HighestBlock) :-
    extract_highest_from_actions(Actions, ActionHighest),
    extract_highest_block_from_effects(RestEffects, RestHighest),
    HighestBlock is max(ActionHighest, RestHighest).

% extract_highest_from_actions(+Actions, -Highest)
extract_highest_from_actions([], 0).
extract_highest_from_actions([newBlock(Value)|Rest], Highest) :-
    extract_highest_from_actions(Rest, RestHighest),
    Highest is max(Value, RestHighest).
extract_highest_from_actions([_|Rest], Highest) :-
    extract_highest_from_actions(Rest, Highest).

% extract_eliminated_blocks_from_effects(+Effects, -AllEliminated)
extract_eliminated_blocks_from_effects([], []).
extract_eliminated_blocks_from_effects([effect(_, Actions)|RestEffects], AllEliminated) :-
    extract_eliminated_from_actions(Actions, ActionEliminated),
    extract_eliminated_blocks_from_effects(RestEffects, RestEliminated),
    append(ActionEliminated, RestEliminated, AllEliminated).

% extract_eliminated_from_actions(+Actions, -Eliminated)
extract_eliminated_from_actions([], []).
extract_eliminated_from_actions([eliminatedBlocks(Blocks)|Rest], AllEliminated) :-
    extract_eliminated_from_actions(Rest, RestEliminated),
    append(Blocks, RestEliminated, AllEliminated).
extract_eliminated_from_actions([_|Rest], Eliminated) :-
    extract_eliminated_from_actions(Rest, Eliminated).

% detect_range_changes_and_create_notifications(+OldRange, +NewRange, +EliminationEffects, -FinalEffects)
detect_range_changes_and_create_notifications(OldRange, NewRange, EliminationEffects, FinalEffects) :-
    (   ranges_are_different(OldRange, NewRange) ->
        find_removed_block(OldRange, NewRange, RemovedBlock),
        find_added_block(OldRange, NewRange, AddedBlock),
        add_range_notifications_to_effects(EliminationEffects, RemovedBlock, AddedBlock, FinalEffects)
    ;   
        FinalEffects = EliminationEffects
    ).

% ranges_are_different(+Range1, +Range2) - Optimizado
ranges_are_different(Range1, Range2) :-
    \+ (length(Range1, Len1), length(Range2, Len2), Len1 = Len2,
        forall(member(X, Range1), member(X, Range2)),
        forall(member(Y, Range2), member(Y, Range1))).

% find_removed_block(+OldRange, +NewRange, -RemovedBlock)
find_removed_block(OldRange, NewRange, RemovedBlock) :-
    member(RemovedBlock, OldRange),
    \+ member(RemovedBlock, NewRange), !.
find_removed_block(_, _, none).

% find_added_block(+OldRange, +NewRange, -AddedBlock)
find_added_block(OldRange, NewRange, AddedBlock) :-
    member(AddedBlock, NewRange),
    \+ member(AddedBlock, OldRange), !.
find_added_block(_, _, none).

% add_range_notifications_to_effects(+EliminationEffects, +RemovedBlock, +AddedBlock, -FinalEffects)
add_range_notifications_to_effects([], RemovedBlock, AddedBlock, [NotificationEffect]) :-
    create_range_notification_actions(RemovedBlock, AddedBlock, Actions),
    (   Actions = [] ->
        NotificationEffect = effect([], [])
    ;   NotificationEffect = effect([], Actions)
    ).

add_range_notifications_to_effects([LastEffect|RestEffects], RemovedBlock, AddedBlock, FinalEffects) :-
    RestEffects = [], !,
    LastEffect = effect(Grid, ExistingActions),
    create_range_notification_actions(RemovedBlock, AddedBlock, NewActions),
    append(ExistingActions, NewActions, AllActions),
    ModifiedLastEffect = effect(Grid, AllActions),
    append(RestEffects, [ModifiedLastEffect], FinalEffects).

add_range_notifications_to_effects([Effect|RestEffects], RemovedBlock, AddedBlock, [Effect|FinalRestEffects]) :-
    add_range_notifications_to_effects(RestEffects, RemovedBlock, AddedBlock, FinalRestEffects).

% create_range_notification_actions(+RemovedBlock, +AddedBlock, -Actions) - Simplificado
create_range_notification_actions(RemovedBlock, AddedBlock, Actions) :-
    (   RemovedBlock \= none -> RemovedAction = [blockRemoved(RemovedBlock)] ; RemovedAction = [] ),
    (   AddedBlock \= none -> AddedAction = [blockAdded(AddedBlock)] ; AddedAction = [] ),
    append(RemovedAction, AddedAction, Actions).