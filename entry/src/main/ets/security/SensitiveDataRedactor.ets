export class SensitiveDataRedactor {
  static redact(value: string): string {
    return value
      .replace(/Bearer\s+[A-Za-z0-9._~+\/-]+/gi, 'Bearer [REDACTED]')
      .replace(/((token|password|secret|apiKey)["']?\s*[:=]\s*)[^,\s}]+/gi,
        '$1[REDACTED]');
  }
}
