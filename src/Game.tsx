import { useEffect, useState } from 'react';
import PengineClient, { PrologTerm } from './PengineClient';
import Board from './Board';
import Block from './Block';
import { delay } from './util';
import MaxBlockDisplay from './MaxBlockDisplay';
import HintSystem from './hintSystem'; // 👈 NUEVO IMPORT

export type Grid = (number | "-")[];
interface EffectTerm extends PrologTerm {
  functor: "effect";
  args: [Grid, EffectInfoTerm[]];
}

type EffectInfoTerm = NewBlockTerm | PrologTerm;
interface NewBlockTerm extends PrologTerm {
  functor: "newBlock";
  args: [number];
}

// 👈 NUEVA INTERFAZ PARA HINTS
interface PrologInterface {
  query: (query: string) => Promise<any>;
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
  const [comboMessage, setComboMessage] = useState<string | null>(null);
  const [comboTimer, setComboTimer] = useState<number | null>(null);
  const [waiting, setWaiting] = useState<boolean>(false);
  
  // 👈 NUEVOS ESTADOS PARA HINTS
  const [showHints, setShowHints] = useState<boolean>(false);
  const [hintUsed, setHintUsed] = useState<boolean>(false);

  useEffect(() => {
    connectToPenginesServer();
  }, []);

  useEffect(() => {
    if (pengine) {
      initGame();
    }
  }, [pengine]);

  // Cleanup del timer cuando el componente se desmonta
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

  async function connectToPenginesServer() {
    setPengine(await PengineClient.create()); 
  }

  async function initGame() {
    const queryS = 'init(Grid, NumOfColumns), randomBlock(Grid, Block)';
    const response = await pengine!.query(queryS);
    setGrid(response['Grid']);
    setShootBlock(response['Block']);
    setNumOfColumns(response['NumOfColumns']);
    
    // Generar el próximo bloque también
    await generateNextBlock(response['Grid']);
  }

  async function generateNextBlock(currentGrid: Grid) {
    const gridS = JSON.stringify(currentGrid).replace(/"/g, '');
    const queryS = `randomBlock(${gridS}, Block)`;
    const response = await pengine!.query(queryS);
    if (response) {
      setNextBlock(response['Block']);
    }
  }

  async function handleLaneClick(lane: number) {
    if (waiting) {
      return;
    }
  
    const gridS = JSON.stringify(grid).replace(/"/g, '');
    const queryS = `shoot(${shootBlock}, ${lane}, ${gridS}, ${numOfColumns}, Effects, ComboCount)`;
    setWaiting(true);
    const response = await pengine.query(queryS);    
    if (response) {      
      // Animar efectos primero
      await animateEffect(response['Effects']);
      
      // Mostrar mensaje de combo total si hay alguno
      if (response['ComboCount'] && response['ComboCount'] > 0) {
        showComboMessage(response['ComboCount']);
      }
      
      // El próximo bloque se convierte en el bloque actual
      setShootBlock(nextBlock);
      
      // Obtener la grilla final de los efectos
      const effects = response['Effects'];
      const lastEffect = effects[effects.length - 1];
      const finalGrid = lastEffect.args[0];
      
      // Generar un nuevo próximo bloque basado en la grilla final
      await generateNextBlock(finalGrid);
      
      // 👈 NUEVO: Resetear hint usado después de cada jugada
      setHintUsed(false);
    } else {
      setWaiting(false);
    }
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
          console.log(`Bloques eliminados: ${eliminatedBlocks.join(', ')}`);
          break;
        default:
          break;
      }
    });
    
    const restEffects = effects.slice(1);
    if (restEffects.length === 0) {
      setWaiting(false);
      return Promise.resolve();
    }
    
    await delay(600);
    return animateEffect(restEffects);
  }
  

  function showComboMessage(comboCount: number) {
    // Limpiar timer anterior si existe
    if (comboTimer) {
      window.clearTimeout(comboTimer);
    }

    // Mostrar mensaje de combo total
    if (comboCount > 1) {
      const message = `¡${comboCount} COMBINACIONES!`;
      setComboMessage(message);
      
      // Ocultar mensaje después de 3 segundos
      const timerId = window.setTimeout(() => {
        setComboMessage(null);
        setComboTimer(null);
      }, 2000);
      
      setComboTimer(timerId);
    }
  }

  // 👈 MODIFICADA: Función del hint como booster de un solo uso
  function handleHintClick() {
    if (waiting || hintUsed) return;
    
    console.log('Activando hint booster...');
    setHintUsed(true);
    setShowHints(true);
  }

  // 👈 NUEVA: Función para cuando los hints terminan de mostrarse
  function handleHintsComplete() {
    setShowHints(false);
  }

  // 👈 NUEVA: Interfaz para comunicación con Prolog para hints
  const prologInterface: PrologInterface = {
    query: async (query: string) => {
      if (!pengine) {
        throw new Error('Pengine not initialized');
      }
      
      try {
        const response = await pengine.query(query);
        return response;
      } catch (error) {
        console.error('Error in Prolog query for hints:', error);
        throw error;
      }
    }
  };

  function handleNextBlockClick() {
    if (nextBlockTimer) return; // Si ya hay un timer activo, no hacer nada
    
    setShowNextBlock(true);
    setNextBlockTimeLeft(10); // Iniciar con 10 segundos
    
    // Crear el intervalo para el countdown
    const countdown = () => {
      setNextBlockTimeLeft(prev => {
        const newTime = prev - 1;
        if (newTime <= 0) {
          // Cuando llega a 0, ocultar y limpiar
          setShowNextBlock(false);
          setNextBlockTimer(null);
          setNextBlockTimeLeft(0);
          return 0;
        }
        return newTime;
      });
    };
    
    // Iniciar el intervalo que se ejecuta cada segundo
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
        <MaxBlockDisplay grid={grid} />
      </div>
      
      {/* Mensaje de combo */}
      {comboMessage && (
        <div className="combo-message">
          {comboMessage}
        </div>
      )}
      
      {/* 👈 MODIFICADO: Contenedor con posición relativa para hints */}
      <div style={{ position: 'relative' }}>
        <Board
          grid={grid}
          numOfColumns={numOfColumns!}
          onLaneClick={handleLaneClick}
        />
        
        {/* 👈 NUEVO: Sistema de hints superpuesto */}
        {shootBlock && (
          <HintSystem
            grid={grid}
            currentBlock={shootBlock}
            numCols={numOfColumns!}
            prologInterface={prologInterface}
            showHints={showHints}
            onHintsComplete={handleHintsComplete}
            waiting={waiting}
          />
        )}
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
          {/* 👈 MODIFICADO: Botón hint como booster de un solo uso */}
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
          <button 
            className='footer-button'
            onClick={handleNextBlockClick}
            disabled={!!nextBlockTimer}
            style={{ 
              backgroundColor: nextBlockTimer ? 'rgb(60, 60, 60)' : (showNextBlock ? 'rgb(50, 50, 54)' : 'rgb(28 28 30)'),
              borderColor: nextBlockTimer ? '#666' : (showNextBlock ? '#ff6b81' : 'purple'),
              cursor: nextBlockTimer ? 'not-allowed' : 'pointer',
              opacity: nextBlockTimer ? 0.6 : 1
            }}
          >
            {nextBlockTimer ? `❓ Next Block (${nextBlockTimeLeft}s)` : '❓ Next Block'}
          </button>
        </div>
      </div>
    </div>
  );
}

export default Game;