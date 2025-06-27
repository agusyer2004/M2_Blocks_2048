import React, { useState, useEffect } from 'react';

interface HintInfo {
  highestBlock: number;
  comboCount: number;
  eliminatedBlocks: number[];
}

interface Hint {
  column: number;
  hintInfo: HintInfo;
}

interface PrologInterface {
  query: (query: string) => Promise<any>;
}

interface HintSystemProps {
  grid: (number | string)[];
  currentBlock: number;
  numCols: number;
  prologInterface: PrologInterface;
  showHints: boolean;
  onHintsComplete?: () => void;
  waiting: boolean;
}

const HintSystem: React.FC<HintSystemProps> = ({ 
  grid, currentBlock, numCols, prologInterface, showHints, onHintsComplete, waiting
}) => {
  const [hints, setHints] = useState<Hint[]>([]);
  const [visible, setVisible] = useState(false);

  const fetchHints = async () => {
    if (!currentBlock || !grid || waiting) return;
    
    try {
      const gridForProlog = grid.map(cell => cell === '-' ? '-' : cell);
      const gridS = `[${gridForProlog.join(',')}]`;
      const hintsQuery = `generate_hints(${gridS}, ${currentBlock}, ${numCols}, Hints)`;
      const result = await prologInterface.query(hintsQuery);
      
      if (result?.Hints?.length > 0) {
        const processedHints = result.Hints.map((hint: any) => {
          if (hint.functor === 'hint' && hint.args?.length === 2) {
            const column = hint.args[0];
            const hintInfoArg = hint.args[1];
            
            let hintInfo: HintInfo = {
              highestBlock: currentBlock,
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
        setVisible(true);
        
        setTimeout(() => {
          setVisible(false);
          setTimeout(() => {
            setHints([]);
            onHintsComplete?.();
          }, 300);
        }, 5000);
      }
    } catch {
      onHintsComplete?.();
    }
  };

  useEffect(() => {
    if (showHints && !waiting) {
      fetchHints();
    }
  }, [showHints]);

  const getHintColor = (comboCount: number) => {
    if (comboCount > 1) return '#f59e0b';
    if (comboCount > 0) return '#eab308';
    return '#6b7280';
  };

  return (
    <div style={{ position: 'absolute', top: 0, left: 0, right: 0, bottom: 0, pointerEvents: 'none', zIndex: 100 }}>
      {hints.map((hint, index) => {
        const leftPosition = ((hint.column - 1) / numCols) * 100 + (100 / numCols / 2);
        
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
              opacity: visible ? 0.9 : 0,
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
  );
};

export default HintSystem;