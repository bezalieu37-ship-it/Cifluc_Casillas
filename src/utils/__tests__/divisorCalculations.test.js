import { encontrarDiscosExatos } from '../divisorCalculations';

describe('encontrarDiscosExatos', () => {
  test('40:1 e 6 divisões requerem 10 furos em um círculo de 15', () => {
    expect(encontrarDiscosExatos(40, 6, [15, 16, 18])).toEqual([
      { disco: 15, furos: 10, exato: true, erro: 0 },
      { disco: 18, furos: 12, exato: true, erro: 0 },
    ]);
  });

  test('não sugere aproximação quando nenhum círculo é exato', () => {
    expect(encontrarDiscosExatos(40, 101, [15, 16, 99])).toEqual([]);
  });

  test('voltas inteiras não exigem avanço de furos', () => {
    expect(encontrarDiscosExatos(40, 5, [15])[0].furos).toBe(0);
  });

  test('rejeita divisões inválidas', () => {
    expect(() => encontrarDiscosExatos(40, 0, [15])).toThrow(RangeError);
    expect(() => encontrarDiscosExatos(40, Number.MAX_SAFE_INTEGER + 1, [15])).toThrow(RangeError);
  });
});
