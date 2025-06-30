export function numberToColor(num: number) { //Para el color de los bloques
    switch (num) {
        case 2: return "#0083bb";
        case 4: return "#fc7f40";
        case 8: return "#e6538a";
        case 16: return "#058555";
        case 32: return "#b82bfa";
        case 64: return "#a24e78";
        case 128: return "#b9c508";
        case 256: return "#00aca9";  
        case 512: return "#3742fa";  
        case 1024: return "#2ed573"; 
        case 2048: return "#ffa502"; 
        case 4096: return "#ff6b81"; 
        case 8192: return "#5f27cd"; 
        case 16384: return "#00d2d3"; 
        default: return "black";
    }
}

export function numberToBorderColor(num: number) { //Para el borde de los bloques
    switch (num) {
        case 2: return "#005580";   
        case 4: return "#cc5520";   
        case 8: return "#b83065";   
        case 16: return "#034030";  
        case 32: return "#8a1fbf";  
        case 64: return "#7a1e58";  
        case 128: return "#908506"; 
        case 256: return "#017270"; 
        case 512: return "#2429c4"; 
        case 1024: return "#1fa84d"; 
        case 2048: return "#cc7a01"; 
        case 4096: return "#cc4c5d"; 
        case 8192: return "#3e1a85"; 
        case 16384: return "#009a9b"; 
        default: return "#333";
    }
}

export function delay(milliseconds: number) {
    return new Promise(resolve => setTimeout(resolve, milliseconds));
}