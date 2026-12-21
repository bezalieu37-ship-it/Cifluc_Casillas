export function encontrarDiscosExatos(relacao, divisoes, discos) {
  if (
    !Number.isSafeInteger(relacao) ||
    relacao <= 0 ||
    !Number.isSafeInteger(divisoes) ||
    divisoes <= 0
  ) {
    throw new RangeError('A relação e o número de divisões devem ser inteiros positivos.');
  }

  const resto = relacao % divisoes;
  let a = resto;
  let b = divisoes;
  while (b !== 0) {
    [a, b] = [b, a % b];
  }
  const numerador = resto / a;
  const denominador = divisoes / a;

  return discos
    .filter((disco) => Number.isSafeInteger(disco) && disco > 0 && disco % denominador === 0)
    .map((disco) => ({
      disco,
      furos: numerador * (disco / denominador),
      exato: true,
      erro: 0,
    }));
}
