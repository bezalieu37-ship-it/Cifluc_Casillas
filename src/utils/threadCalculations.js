const DIAMETRO_MENOR_UM_PASSO = new Set(['TRAPEZOIDAL', 'ACME', 'QUADRADA', 'DENTE DE SERRA']);

export function calcularDiametroMenorPorca(tipoRosca, diametro, passo) {
  if (DIAMETRO_MENOR_UM_PASSO.has(tipoRosca)) {
    return diametro - passo;
  }

  if (
    tipoRosca.includes('BSW') ||
    tipoRosca.includes('BSF') ||
    tipoRosca.includes('WHITWORTH') ||
    tipoRosca.includes('BSP')
  ) {
    return diametro - 1.2806 * passo;
  }

  if (tipoRosca === 'REDONDA (DIN 405)') {
    return diametro - 0.65 * passo;
  }

  return diametro - 1.0825 * passo;
}
