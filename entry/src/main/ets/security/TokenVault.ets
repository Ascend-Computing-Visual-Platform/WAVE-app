import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';

const TOKEN_ALIAS: string = 'wave.mobile.access-token';

export class TokenVault {
  private readonly encoder: util.TextEncoder = util.TextEncoder.create('utf-8');
  private readonly decoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  async save(token: string): Promise<void> {
    await this.clear();
    const attributes: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    attributes.set(asset.Tag.ALIAS, this.encoder.encodeInto(TOKEN_ALIAS));
    attributes.set(asset.Tag.SECRET, this.encoder.encodeInto(token));
    attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
    try {
      await asset.add(attributes);
    } catch (error) {
      if (error instanceof Error) {
        throw error;
      }
      throw new Error('无法将访问令牌写入 Asset Store');
    }
  }

  async load(): Promise<string> {
    const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    query.set(asset.Tag.ALIAS, this.encoder.encodeInto(TOKEN_ALIAS));
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const rows: Array<asset.AssetMap> = await asset.query(query);
      if (rows.length === 0) {
        return '';
      }
      const secret: asset.Value | undefined = rows[0].get(asset.Tag.SECRET);
      if (secret instanceof Uint8Array) {
        return this.decoder.decodeToString(secret);
      }
      return '';
    } catch (error) {
      return '';
    }
  }

  async clear(): Promise<void> {
    const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    query.set(asset.Tag.ALIAS, this.encoder.encodeInto(TOKEN_ALIAS));
    try {
      await asset.remove(query);
    } catch (error) {
      // Asset not found and service-unavailable errors leave no plaintext fallback.
    }
  }
}
