import { useEffect, useState } from 'react';

type Grid = (number | "-")[];

interface MaxBlockDisplayProps {
  grid: Grid;
}

function MaxBlockDisplay({ grid }: MaxBlockDisplayProps) {
  const [maxValue, setMaxValue] = useState<number>(0);

  // Función para encontrar el valor máximo en la grid
  const findMaxValue = (gameGrid: Grid): number => {
    let max = 0;
    
    gameGrid.forEach(cell => {
      if (typeof cell === 'number' && cell > max) {
        max = cell;
      }
    });
    
    return max;
  };

  // Efecto para actualizar el valor máximo cuando cambia la grid
  useEffect(() => {
    const newMaxValue = findMaxValue(grid);
    setMaxValue(newMaxValue);
  }, [grid]);

  if (maxValue === 0) return null;

  return (
    <div className="max-block-display">
      <span className="max-block-label">Bloque máximo:</span>
      <span className="max-block-value">{maxValue}</span>
    </div>
  );
}

export default MaxBlockDisplay;