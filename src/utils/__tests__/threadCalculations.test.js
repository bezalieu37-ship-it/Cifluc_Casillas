import { calcularDiametroMenorPorca } from '../threadCalculations';

describe('calcularDiametroMenorPorca', () => {
  test('calculates the basic metric minor diameter separately from the tapping drill', () => {
    expect(calcularDiametroMenorPorca('MÉTRICA ISO GROSSA', 10, 1.5)).toBeCloseTo(8.37625);
    expect(calcularDiametroMenorPorca('MÉTRICA ISO FINA', 10, 0.75)).toBeCloseTo(9.188125);
  });

  test('calculates the basic minor diameter for UNC and UNF threads', () => {
    expect(calcularDiametroMenorPorca('UNC (POLEGADA GROSSA)', 6.35, 1.27)).toBeCloseTo(
      6.35 - 1.0825 * 1.27,
    );
    expect(calcularDiametroMenorPorca('UNF (POLEGADA FINA)', 6.35, 0.907)).toBeCloseTo(
      6.35 - 1.0825 * 0.907,
    );
  });

  test('preserves the diameter minus pitch for trapezoidal threads', () => {
    expect(calcularDiametroMenorPorca('TRAPEZOIDAL', 10, 2)).toBe(8);
  });

  test('preserves Whitworth and NPT profile calculations', () => {
    expect(calcularDiametroMenorPorca('WHITWORTH BSW', 9.52, 1.587)).toBeCloseTo(
      9.52 - 1.2806 * 1.587,
    );
    expect(calcularDiametroMenorPorca('NPT', 10.24, 0.941)).toBeCloseTo(10.24 - 1.0825 * 0.941);
  });
});
