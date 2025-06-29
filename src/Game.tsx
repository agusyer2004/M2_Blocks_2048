import { useEffect, useState } from 'react';
import PengineClient, { PrologTerm } from './PengineClient';
import Board from './Board';
import Block from './Block';
import { delay } from './util';

export type Grid = (number | "-")[];
interface EffectTerm extends PrologTerm {
  functor: "effect";
  args: [Grid, EffectInfoTerm[]];
}

type EffectInfoTerm = NewBlockTerm | BlockRemovedTerm | BlockAddedTerm | PrologTerm;

interface BlockRemovedTerm extends PrologTerm {
  functor: "blockRemoved";
  args: [number];
}

interface BlockAddedTerm extends PrologTerm {
  functor: "blockAdded";
  args: [number];
}
interface NewBlockTerm extends PrologTerm {
  functor: "newBlock";
  args: [number];
}

interface BlockChangeMessage {
  id: string;
  message: string;
  type: 'removed' | 'added';
  timestamp: number;
}

interface HintInfo {
  highestBlock: number;
  comboCount: number;
  eliminatedBlocks: number[];
}

interface Hint {
  column: number;
  hintInfo: HintInfo;
}

function Game() {
  const [pengine, setPengine] = useState<any>(null);
  const [grid, setGrid] = useState<Grid | null>(null);
  const [numOfColumns, setNumOfColumns] = useState<number | null>(null);
  const [score, setScore] = useState<number>(0);
  const [shootBlock, setShootBlock] = useState<number | null>(null);
  const [nextBlock, setNextBlock] = useState<number | null>(null);
  const [showNextBlock, setShowNextBlock] = useState<boolean>(false);
  const [nextBlockTimer, setNextBlockTimer] = useState<number | null>(null);
  const [nextBlockTimeLeft, setNextBlockTimeLeft] = useState<number>(0);
  const [savedTime, setSavedTime] = useState<number>(0); // NUEVO: tiempo guardado durante pausa
  const [comboMessage, setComboMessage] = useState<string | null>(null);
  const [comboTimer, setComboTimer] = useState<number | null>(null);
  const [waiting, setWaiting] = useState<boolean>(false);
  const [blockChangeMessages, setBlockChangeMessages] = useState<BlockChangeMessage[]>([]);
  const [blockChangeTimer, setBlockChangeTimer] = useState<number | null>(null);
  const [showHints, setShowHints] = useState<boolean>(false);
  const [hintUsed, setHintUsed] = useState<boolean>(false);
  const [hints, setHints] = useState<Hint[]>([]);
  const [hintsVisible, setHintsVisible] = useState<boolean>(false);
  const [maxValue, setMaxValue] = useState<number>(0);
  const [eliminatedMessage, setEliminatedMessage] = useState<string | null>(null);
  const [eliminatedTimer, setEliminatedTimer] = useState<number | null>(null);

  useEffect(() => {
    connectToPenginesServer();
  }, []);

  useEffect(() => {
    if (pengine) {
      initGame();
    }
  }, [pengine]);

  useEffect(() => {
    return () => {
      if (nextBlockTimer) {
        window.clearInterval(nextBlockTimer);
      }
      if (comboTimer) {
        window.clearTimeout(comboTimer);
      }
    };
  }, [nextBlockTimer, comboTimer]);

  // Controlar pausa/reanudación del timer basado en waiting
  useEffect(() => {
    console.log('🔄 useEffect timer - showNextBlock:', showNextBlock, 'waiting:', waiting, 'nextBlockTimer:', nextBlockTimer, 'savedTime:', savedTime);
    
    if (showNextBlock) { // Solo si Next Block está activo
      if (waiting && nextBlockTimer) {
        // PAUSAR: Guardar tiempo actual y detener timer
        console.log('⏸️ PAUSANDO timer en:', nextBlockTimeLeft);
        setSavedTime(nextBlockTimeLeft);
        window.clearInterval(nextBlockTimer);
        setNextBlockTimer(null);
      } else if (!waiting && !nextBlockTimer && savedTime > 0) {
        // REANUDAR: Continuar desde tiempo guardado
        console.log('▶️ REANUDANDO timer desde:', savedTime);
        startTimerFromSavedTime(savedTime);
      }
    }
  }, [waiting, showNextBlock]);

  function startTimerFromSavedTime(timeToStart: number) {
    console.log('🚀 startTimerFromSavedTime con tiempo:', timeToStart);
    console.log('🚀 Estado actual nextBlockTimer:', nextBlockTimer);
    console.log('🚀 Estado actual comboTimer:', comboTimer);
    
    setNextBlockTimeLeft(timeToStart);
    
    const countdown = () => {
      setNextBlockTimeLeft(prev => {
        const newTime = prev - 1;
        console.log('🚀 Timer Next Block contando:', newTime);
        if (newTime <= 0) {
          console.log('🚀 Timer Next Block terminado');
          setShowNextBlock(false);
          setNextBlockTimer(null);
          setNextBlockTimeLeft(0);
          setSavedTime(0);
          return 0;
        }
        return newTime;
      });
    };
    
    const nextBlockIntervalId = window.setInterval(countdown, 1000);
    console.log('🚀 Nuevo nextBlockTimer ID:', nextBlockIntervalId);
    setNextBlockTimer(nextBlockIntervalId);
  }

  useEffect(() => {
    if (showHints && !waiting && shootBlock && grid) {
      fetchHints();
    }
  }, [showHints]);

  useEffect(() => {
    if (grid) {
      const newMaxValue = findMaxValue(grid);
      setMaxValue(newMaxValue);
    }
  }, [grid]);

  async function connectToPenginesServer() {
    setPengine(await PengineClient.create()); 
  }

  async function initGame() {
    const queryS = 'init(Grid, NumOfColumns), randomBlock(Grid, Block)';
    const response = await pengine!.query(queryS);
    setGrid(response['Grid']);
    setShootBlock(response['Block']);
    setNumOfColumns(response['NumOfColumns']);
    
    await generateNextBlock(response['Grid']);
  }

  async function verifyBlockIsInValidRange(currentGrid: Grid, block: number): Promise<boolean> {
    try {
      const gridS = JSON.stringify(currentGrid).replace(/"/g, '');
      const queryS = `maxBlock(${gridS}, Max), allowed_range(Max, Range), member(${block}, Range)`;
      const response = await pengine!.query(queryS);
      return !!response; 
    } catch (error) {
      console.error('Error verificando rango válido:', error);
      return false;
    }
  }

  async function generateNextBlock(currentGrid: Grid) {
    const gridS = JSON.stringify(currentGrid).replace(/"/g, '');
    const queryS = `randomBlock(${gridS}, Block)`;
    const response = await pengine!.query(queryS);
    if (response) {
      setNextBlock(response['Block']);
    }
  }

  function findMaxValue(gameGrid: Grid): number {
    let max = 0;
    
    gameGrid.forEach(cell => {
      if (typeof cell === 'number' && cell > max) {
        max = cell;
      }
    });
    
    return max;
  }

  async function fetchHints() {
    if (!shootBlock || !grid || waiting) return;
    
    try {
      const gridForProlog = grid.map(cell => cell === '-' ? '-' : cell);
      const gridS = `[${gridForProlog.join(',')}]`;
      const hintsQuery = `generate_hints(${gridS}, ${shootBlock}, ${numOfColumns}, Hints)`;
      const result = await pengine!.query(hintsQuery);
      
      if (result?.Hints?.length > 0) {
        const processedHints = result.Hints.map((hint: any) => {
          if (hint.functor === 'hint' && hint.args?.length === 2) {
            const column = hint.args[0];
            const hintInfoArg = hint.args[1];
            
            let hintInfo: HintInfo = {
              highestBlock: shootBlock,
              comboCount: 0,
              eliminatedBlocks: []
            };
            
            if (hintInfoArg.functor === 'hint_info' && hintInfoArg.args?.length === 3) {
              hintInfo = {
                highestBlock: hintInfoArg.args[0],
                comboCount: hintInfoArg.args[1],
                eliminatedBlocks: Array.isArray(hintInfoArg.args[2]) ? hintInfoArg.args[2] : []
              };
            }
            
            return { column, hintInfo };
          }
          return null;
        }).filter(Boolean);
        
        setHints(processedHints);
        setHintsVisible(true);
        
        setTimeout(() => {
          setHintsVisible(false);
          setTimeout(() => {
            setHints([]);
            handleHintsComplete();
          }, 300);
        }, 5000);
      }
    } catch {
      handleHintsComplete();
    }
  }

  function getHintColor(comboCount: number) {
    if (comboCount > 1) return '#f59e0b';
    if (comboCount > 0) return '#eab308';
    return '#6b7280';
  }

  async function handleLaneClick(lane: number) {
    if (waiting) {
      return;
    }
  
    // PAUSAR TIMER: waiting = true activará el useEffect que guarda el tiempo
    setWaiting(true);
    
    const gridS = JSON.stringify(grid).replace(/"/g, '');
    const queryS = `shoot(${shootBlock}, ${lane}, ${gridS}, ${numOfColumns}, Effects, ComboCount)`;
    
    const response = await pengine.query(queryS);    
    if (response) {      
      await animateEffect(response['Effects']);
      
      // Mostrar mensaje de combo SOLO UNA VEZ al final de todas las animaciones
      if (response['ComboCount'] && response['ComboCount'] > 0) {
        showComboMessage(response['ComboCount']);
      }
      
      const effects = response['Effects'];
      const lastEffect = effects[effects.length - 1];
      const finalGrid = lastEffect.args[0];
      
      if (nextBlock) {
        const isNextBlockValid = await verifyBlockIsInValidRange(finalGrid, nextBlock);
        if (isNextBlockValid) {
          setShootBlock(nextBlock);
        } else {
          console.log(`NextBlock ${nextBlock} no es válido para la grilla final, generando nuevo...`);
          const gridS = JSON.stringify(finalGrid).replace(/"/g, '');
          const queryS = `randomBlock(${gridS}, Block)`;
          const newBlockResponse = await pengine.query(queryS);
          if (newBlockResponse && newBlockResponse['Block']) {
            setShootBlock(newBlockResponse['Block']);
          } else {
            setShootBlock(2);
          }
        }
      }
      
      await generateNextBlock(finalGrid);
      setHintUsed(false);
    }
    
    // REANUDAR TIMER: waiting = false activará el useEffect que reanuda desde tiempo guardado
    setWaiting(false);
  }
  
  async function animateEffect(effects: EffectTerm[]): Promise<void> {
    if (effects.length === 0) {
      setWaiting(false);
      return Promise.resolve();
    }

    const effect = effects[0];    
    const [effectGrid, effectInfo] = effect.args;
    setGrid(effectGrid);
    
    effectInfo.forEach((effectInfoItem) => {
      const { functor, args } = effectInfoItem;
      switch (functor) {
        case 'newBlock':
          setScore(score => score + args[0]);
          break;
        case 'combo':
          const comboCount = args[0];
          console.log(`¡${comboCount} combinaciones en este paso!`);
          break;
        case 'eliminatedBlocks':
          const eliminatedBlocks = args[0];
          console.log(`Bloques eliminados de la grilla: ${eliminatedBlocks.join(', ')}`);
          break;
        case 'blockRemoved':
          const removedBlock = args[0];
          console.log(`🔴 Bloque ${removedBlock} eliminado del rango de disparo`);
          addBlockChangeMessage(`Bloque ${removedBlock} eliminado del rango`, 'removed');
          break;
        case 'blockAdded':
          const addedBlock = args[0];
          console.log(`🟢 Nuevo bloque ${addedBlock} añadido al rango de disparo`);
          addBlockChangeMessage(`¡Nuevo bloque ${addedBlock} disponible!`, 'added');
          break;
        default:
          break;
      }
    });

    function addBlockChangeMessage(message: string, type: 'removed' | 'added') {
      const newMessage: BlockChangeMessage = {
        id: `${Date.now()}-${Math.random()}`,
        message,
        type,
        timestamp: Date.now()
      };

      setBlockChangeMessages(prev => [...prev, newMessage]);

      setTimeout(() => {
        setBlockChangeMessages(prev => prev.filter(msg => msg.id !== newMessage.id));
      }, 3000);
    }
    
    const restEffects = effects.slice(1);
    if (restEffects.length === 0) {
      setWaiting(false);
      return Promise.resolve();
    }
    
    await delay(600);
    return animateEffect(restEffects);
  }
  

  async function showComboMessage(comboCount: number) {
    console.log('🎯 showComboMessage llamada con:', comboCount);
    console.log('🎯 Estado actual comboTimer:', comboTimer);
    console.log('🎯 Estado actual nextBlockTimer:', nextBlockTimer);
    
    // Limpiar timer de combo anterior (NO tocar nextBlockTimer)
    if (comboTimer) {
      console.log('🎯 Limpiando comboTimer anterior');
      window.clearTimeout(comboTimer);
      setComboTimer(null);
    }

    if (comboCount > 1) {
      const message = `¡${comboCount} COMBINACIONES!`;
      console.log('🎯 Mostrando mensaje:', message);
      setComboMessage(message);

      await delay(2000);
      console.log('🎯 Limpiando mensaje de combo después de 2s');
      setComboMessage(null);
      setComboTimer(null);
    }
  }

  function handleHintClick() {
    if (waiting || hintUsed) return;
    
    console.log('Activando hint booster...');
    setHintUsed(true);
    setShowHints(true);
  }

  function handleHintsComplete() {
    setShowHints(false);
  }

  function handleNextBlockClick() {
    if (nextBlockTimer || waiting || showNextBlock) return; // No permitir si ya está activo
    
    setShowNextBlock(true);
    setNextBlockTimeLeft(10);
    setSavedTime(10); // Guardar tiempo inicial
    
    const countdown = () => {
      setNextBlockTimeLeft(prev => {
        const newTime = prev - 1;
        if (newTime <= 0) {
          setShowNextBlock(false);
          setNextBlockTimer(null);
          setNextBlockTimeLeft(0);
          setSavedTime(0);
          return 0;
        }
        return newTime;
      });
    };
    
    const intervalId = window.setInterval(countdown, 1000);
    setNextBlockTimer(intervalId);
  }

  if (grid === null) {
    return null;
  }
  
  return (
    <div className="game">
      <div className="header">
        <div className="score">{score}</div>
        
        {/* Mostrar bloque máximo */}
        {maxValue > 0 && (
          <div className="max-block-display">
            <span className="max-block-label">Bloque máximo:</span>
            <span className="max-block-value">{maxValue}</span>
          </div>
        )}
      </div>
      
      {/* Mensajes de combo */}
      {comboMessage && (
        <div className="combo-message">
          {comboMessage}
        </div>
      )}
      {blockChangeMessages.map((msg, index) => (
        <div
          key={msg.id}
          className={`block-change-message ${msg.type}`}
          style={{
            top: `${20 + (index * 8)}%`, 
            animationDelay: `${index * 0.1}s` 
          }}
        >
          {msg.message}
        </div>
      ))}
      
      {/* Board con hints overlay */}
      <div style={{ position: 'relative' }}>
        <Board
          grid={grid}
          numOfColumns={numOfColumns!}
          onLaneClick={handleLaneClick}
        />
        
        {/* Hints overlay */}
        <div style={{ position: 'absolute', top: 0, left: 0, right: 0, bottom: 0, pointerEvents: 'none', zIndex: 100 }}>
          {hints.map((hint, index) => {
            const leftPosition = ((hint.column - 1) / numOfColumns!) * 100 + (100 / numOfColumns! / 2);
            
            return (
              <div
                key={`hint-${hint.column}`}
                style={{
                  position: 'absolute',
                  top: '8px',
                  left: `${leftPosition}%`,
                  transform: 'translateX(-50%)',
                  background: getHintColor(hint.hintInfo.comboCount),
                  color: 'white',
                  padding: '6px 8px',
                  borderRadius: '6px',
                  fontSize: '12px',
                  fontWeight: 'bold',
                  textAlign: 'center',
                  minWidth: '45px',
                  opacity: hintsVisible ? 0.9 : 0,
                  transition: 'all 0.3s ease',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: '2px'
                }}
              >
                <div style={{ fontSize: '8px', opacity: 0.8 }}>C{hint.column}</div>
                <div style={{ fontSize: '16px' }}>{hint.hintInfo.comboCount}</div>
                <div style={{ fontSize: '10px', opacity: 0.9 }}>{hint.hintInfo.highestBlock}</div>
              </div>
            );
          })}
        </div>
      </div>
      
      <div className='footer'>
        <div style={{ display: 'flex', gap: '15px', alignItems: 'center' }}>
          <div className='blockShoot'>
            <Block value={shootBlock!} position={[0, 0]} />
          </div>
          {showNextBlock && nextBlock && (
            <div className='blockShoot'>
              <Block value={nextBlock} position={[0, 0]} />
            </div>
          )}
        </div>
        <div className='footer-buttons'>
          {/* Botón Hint */}
          <button 
            className='footer-button'
            onClick={handleHintClick}
            disabled={waiting || hintUsed}
            style={{ 
              backgroundColor: hintUsed ? 'rgb(60, 60, 60)' : (showHints ? 'rgb(147, 51, 234)' : 'rgb(28 28 30)'),
              borderColor: hintUsed ? '#666' : (showHints ? '#a855f7' : 'purple'),
              opacity: (waiting || hintUsed) ? 0.6 : 1,
              cursor: (waiting || hintUsed) ? 'not-allowed' : 'pointer'
            }}
          >
            {hintUsed ? '👁️ Usado' : (showHints ? '👁️ Mostrando...' : '👁️ Hint')}
          </button>
          
          {/* Botón Next Block que NO se puede presionar mientras esté activo */}
          <button 
            className='footer-button'
            onClick={handleNextBlockClick}
            disabled={showNextBlock} // Deshabilitado mientras Next Block esté activo
            style={{ 
              backgroundColor: showNextBlock ? 'rgb(60, 60, 60)' : 'rgb(28 28 30)',
              borderColor: showNextBlock ? '#666' : 'purple',
              cursor: showNextBlock ? 'not-allowed' : 'pointer',
              opacity: showNextBlock ? 0.6 : 1
            }}
          >
            {showNextBlock ? 
              `❓ Next Block (${nextBlockTimeLeft}s${waiting ? ' ⏸️' : ''})` : 
              '❓ Next Block'
            }
          </button>
        </div>
      </div>
    </div>
  );
}

export default Game;