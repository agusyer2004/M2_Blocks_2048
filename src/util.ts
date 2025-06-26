export function numberToColor(num: number) {
    switch (num) {
        case 2: return "#0083bb";
        case 4: return "#fc7f40";
        case 8: return "#e6538a";
        case 16: return "#058555";
        case 32: return "#b82bfa";
        case 64: return "#a24e78";
        case 128: return "#b9c508";
        case 256: return "#00aca9";  // Rojo coral
        case 512: return "#3742fa";  // Azul violeta
        case 1024: return "#2ed573"; // Verde menta
        case 2048: return "#ffa502"; // Naranja dorado
        case 4096: return "#ff6b81"; // Rosa salmón
        case 8192: return "#5f27cd"; // Púrpura intenso
        case 16384: return "#00d2d3"; // Turquesa
        default: return "black";
    }
}

export function numberToBorderColor(num: number) {
    switch (num) {
        case 2: return "#005580";   // Azul más oscuro
        case 4: return "#cc5520";   // Naranja más oscuro
        case 8: return "#b83065";   // Rosa más oscuro
        case 16: return "#034030";  // Verde más oscuro
        case 32: return "#8a1fbf";  // Púrpura más oscuro
        case 64: return "#7a1e58";  // Marrón más oscuro
        case 128: return "#908506"; // Amarillo más oscuro
        case 256: return "#017270"; // Rojo coral más oscuro
        case 512: return "#2429c4"; // Azul violeta más oscuro
        case 1024: return "#1fa84d"; // Verde menta más oscuro
        case 2048: return "#cc7a01"; // Naranja dorado más oscuro
        case 4096: return "#cc4c5d"; // Rosa salmón más oscuro
        case 8192: return "#3e1a85"; // Púrpura intenso más oscuro
        case 16384: return "#009a9b"; // Turquesa más oscuro
        default: return "#333";
    }
}

export function delay(milliseconds: number) {
    return new Promise(resolve => setTimeout(resolve, milliseconds));
}