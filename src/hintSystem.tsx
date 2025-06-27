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
  grid, 
  currentBlock, 
  numCols, 
  prologInterface,
  showHints,
  onHintsComplete,
  waiting
}) => {
  const [hints, setHints] = useState<Hint[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [visible, setVisible] = useState(false);
  const [bestMove, setBestMove] = useState<number | null>(null);

  // Función para obtener hints desde Prolog
  const fetchHints = async () => {
    if (!currentBlock || !grid || waiting) return;
    
    setLoading(true);
    setError(null);
    
    try {
      // Convertir grid a formato Prolog
      const gridForProlog = grid.map(cell => cell === '-' ? '-' : cell);
      const gridS = `[${gridForProlog.join(',')}]`;
      
      // Llamada a Prolog para generar hints
      const hintsQuery = `generate_hints(${gridS}, ${currentBlock}, ${numCols}, Hints)`;
      const result = await prologInterface.query(hintsQuery);
      
      if (result && result.Hints && result.Hints.length > 0) {
        // Procesar hints
        const processedHints = result.Hints.map((hint: any) => {
          if (hint.functor === 'hint' && hint.args && hint.args.length === 2) {
            const column = hint.args[0];
            const hintInfoArg = hint.args[1];
            
            let hintInfo: HintInfo;
            if (hintInfoArg.functor === 'hint_info' && hintInfoArg.args && hintInfoArg.args.length === 3) {
              hintInfo = {
                highestBlock: hintInfoArg.args[0],
                comboCount: hintInfoArg.args[1],
                eliminatedBlocks: Array.isArray(hintInfoArg.args[2]) ? hintInfoArg.args[2] : []
              };
            } else {
              hintInfo = {
                highestBlock: currentBlock,
                comboCount: 0,
                eliminatedBlocks: []
              };
            }
            
            return { column, hintInfo };
          }
          return null;
        }).filter((hint: any) => hint !== null);
        
        setHints(processedHints);
        
        // Determinar la mejor jugada
        if (processedHints.length > 0) {
          const best = processedHints.reduce((prev: Hint, current: Hint) => {
            // Prioridad: más combos > bloque más alto > más eliminaciones
            if (current.hintInfo.comboCount > prev.hintInfo.comboCount) return current;
            if (current.hintInfo.comboCount === prev.hintInfo.comboCount && 
                current.hintInfo.highestBlock > prev.hintInfo.highestBlock) return current;
            if (current.hintInfo.comboCount === prev.hintInfo.comboCount && 
                current.hintInfo.highestBlock === prev.hintInfo.highestBlock &&
                current.hintInfo.eliminatedBlocks.length > prev.hintInfo.eliminatedBlocks.length) return current;
            return prev;
          });
          setBestMove(best.column);
        }
        
        if (processedHints.length > 0) {
          setVisible(true);
          
          // Auto-ocultar después de 5 segundos
          setTimeout(() => {
            setVisible(false);
            setTimeout(() => {
              setHints([]);
              setBestMove(null);
              onHintsComplete?.();
            }, 300);
          }, 5000);
        } else {
          setError('No hay jugadas disponibles');
          setTimeout(() => {
            setError(null);
            onHintsComplete?.();
          }, 2000);
        }
        
      } else {
        setError('No se pudieron calcular los hints');
        setTimeout(() => {
          setError(null);
          onHintsComplete?.();
        }, 3000);
      }
    } catch (error) {
      setError('Error al calcular hints');
      setTimeout(() => {
        setError(null);
        onHintsComplete?.();
      }, 3000);
    } finally {
      setLoading(false);
    }
  };

  // Ejecutar hints cuando se solicite
  useEffect(() => {
    if (showHints && !waiting) {
      fetchHints();
    }
  }, [showHints]);

  // Función para obtener el color del hint
  const getHintColor = (hint: Hint): string => {
    const { hintInfo, column } = hint;
    
    // Mejor jugada
    if (column === bestMove) {
      return 'linear-gradient(135deg, #10b981 0%, #059669 100%)'; // Verde
    }
    
    // Múltiples combos
    if (hintInfo.comboCount > 1) {
      return 'linear-gradient(135deg, #f59e0b 0%, #d97706 100%)'; // Naranja
    }
    
    // Un combo
    if (hintInfo.comboCount > 0) {
      return 'linear-gradient(135deg, #eab308 0%, #ca8a04 100%)'; // Amarillo
    }
    
    // Elimina bloques
    if (hintInfo.eliminatedBlocks.length > 0) {
      return 'linear-gradient(135deg, #8b5cf6 0%, #7c3aed 100%)'; // Morado
    }
    
    // Mejora el bloque
    if (hintInfo.highestBlock > currentBlock) {
      return 'linear-gradient(135deg, #3b82f6 0%, #2563eb 100%)'; // Azul
    }
    
    // Sin efecto especial
    return 'linear-gradient(135deg, #6b7280 0%, #4b5563 100%)'; // Gris
  };

  // Función para formatear el contenido del hint de forma compacta
  const formatHintContent = (hintInfo: HintInfo) => {
    const parts = [];
    
    // Priorizar la información más importante
    if (hintInfo.comboCount > 0) {
      parts.push(`⚡${hintInfo.comboCount}`);
    }
    
    if (hintInfo.highestBlock !== currentBlock) {
      parts.push(`→${hintInfo.highestBlock}`);
    }
    
    if (hintInfo.eliminatedBlocks.length > 0) {
      parts.push(`🗑${hintInfo.eliminatedBlocks.length}`);
    }
    
    // Si no hay efectos especiales, mostrar "OK"
    return parts.length > 0 ? parts.join(' ') : 'OK';
  };

  return (
    <div className="hint-system" style={{ position: 'relative', width: '100%', height: '100%' }}>
      {/* Contenedor principal de hints */}
      <div style={{
        position: 'absolute',
        top: 0,
        left: 0,
        right: 0,
        bottom: 0,
        pointerEvents: 'none',
        zIndex: 100
      }}>
        
        {/* Loading */}
        {loading && (
          <div style={{
            position: 'absolute',
            top: '20px',
            left: '50%',
            transform: 'translateX(-50%)',
            background: 'rgba(0, 0, 0, 0.85)',
            color: 'white',
            padding: '12px 20px',
            borderRadius: '12px',
            backdropFilter: 'blur(8px)',
            boxShadow: '0 8px 32px rgba(0, 0, 0, 0.3)',
            zIndex: 1000
          }}>
            <div style={{ display: 'flex', alignItems: 'center', fontSize: '14px' }}>
              <div style={{
                width: '16px',
                height: '16px',
                border: '2px solid rgba(255, 255, 255, 0.3)',
                borderTop: '2px solid white',
                borderRadius: '50%',
                marginRight: '12px',
                animation: 'spin 1s linear infinite'
              }} />
              Calculando hints...
            </div>
          </div>
        )}
        
        {/* Error */}
        {error && (
          <div style={{
            position: 'absolute',
            top: '20px',
            left: '50%',
            transform: 'translateX(-50%)',
            background: 'linear-gradient(135deg, #ef4444 0%, #dc2626 100%)',
            color: 'white',
            padding: '12px 20px',
            borderRadius: '12px',
            maxWidth: '300px',
            textAlign: 'center',
            fontSize: '14px',
            fontWeight: '500',
            boxShadow: '0 8px 32px rgba(239, 68, 68, 0.3)',
            zIndex: 1000
          }}>
            {error}
          </div>
        )}
        
        {/* Hints */}
        {hints.map((hint, index) => {
          const leftPosition = ((hint.column - 1) / numCols) * 100 + (100 / numCols / 2);
          const hintContent = formatHintContent(hint.hintInfo);
          const isBestMove = hint.column === bestMove;
          
          return (
            <div
              key={`hint-${hint.column}-${index}`}
              style={{
                position: 'absolute',
                top: '10px',
                left: `${leftPosition}%`,
                background: getHintColor(hint),
                color: 'white',
                padding: '4px 8px', // Padding más compacto
                borderRadius: '6px',
                fontSize: '10px', // Texto más pequeño
                fontWeight: '600',
                border: isBestMove ? '2px solid #fbbf24' : '1px solid rgba(255, 255, 255, 0.2)',
                boxShadow: isBestMove 
                  ? '0 4px 16px rgba(251, 191, 36, 0.4)' 
                  : '0 2px 8px rgba(0, 0, 0, 0.2)',
                zIndex: isBestMove ? 1001 : 1000,
                opacity: visible ? 0.95 : 0,
                transform: visible 
                  ? 'translateX(-50%) translateY(0)' 
                  : 'translateX(-50%) translateY(-8px)',
                transition: 'all 0.3s cubic-bezier(0.4, 0, 0.2, 1)',
                minWidth: '50px', // Ancho mínimo más pequeño
                maxWidth: '65px', // Ancho máximo para evitar superposición
                textAlign: 'center',
                backdropFilter: 'blur(8px)',
                whiteSpace: 'nowrap', // Evitar que el texto se rompa en múltiples líneas
                overflow: 'hidden' // Ocultar contenido que se desborde
              }}
            >
              {/* Indicador de mejor jugada */}
              {isBestMove && (
                <div style={{
                  fontSize: '8px',
                  fontWeight: '700',
                  marginBottom: '1px',
                  color: '#fbbf24',
                  textShadow: '0 1px 2px rgba(0, 0, 0, 0.5)'
                }}>
                  💡
                </div>
              )}
              
              {/* Número de columna y contenido en una sola línea */}
              <div style={{
                fontSize: '9px',
                fontWeight: '700',
                lineHeight: '1.2'
              }}>
                C{hint.column}
              </div>
              
              {/* Contenido del hint compacto */}
              <div style={{
                fontSize: '9px',
                fontWeight: '600',
                lineHeight: '1.1',
                marginTop: '1px'
              }}>
                {formatHintContent(hint.hintInfo)}
              </div>
              
              {/* Flecha hacia abajo */}
              <div style={{
                position: 'absolute',
                top: '100%',
                left: '50%',
                transform: 'translateX(-50%)',
                width: 0,
                height: 0,
                borderLeft: '6px solid transparent',
                borderRight: '6px solid transparent',
                borderTop: '6px solid rgba(255, 255, 255, 0.9)',
                filter: 'drop-shadow(0 2px 4px rgba(0, 0, 0, 0.1))'
              }} />
            </div>
          );
        })}
        
        {/* Información adicional */}
        {visible && bestMove && hints.length > 1 && (
          <div style={{
            position: 'absolute',
            bottom: '20px',
            left: '50%',
            transform: 'translateX(-50%)',
            background: 'rgba(16, 185, 129, 0.9)',
            color: 'white',
            padding: '8px 16px',
            borderRadius: '20px',
            fontSize: '12px',
            fontWeight: '600',
            backdropFilter: 'blur(8px)',
            boxShadow: '0 4px 16px rgba(16, 185, 129, 0.3)',
            zIndex: 1000,
            opacity: visible ? 0.9 : 0,
            transition: 'opacity 0.3s ease'
          }}>
            💡 Mejor opción: Columna {bestMove}
          </div>
        )}
      </div>

      {/* CSS para animaciones */}
      <style>{`
        @keyframes spin {
          0% { transform: rotate(0deg); }
          100% { transform: rotate(360deg); }
        }
      `}</style>
    </div>
  );
};

export default HintSystem;