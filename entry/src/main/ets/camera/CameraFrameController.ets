import {
  abilityAccessCtrl,
  Context,
  PermissionRequestResult,
  Permissions
} from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { camera } from '@kit.CameraKit';
import { image } from '@kit.ImageKit';

export interface CameraFrameListener {
  onFrame(jpeg: ArrayBuffer): void;
  onStatus(message: string, ready: boolean): void;
}

export class CameraFrameController {
  private readonly context: Context;
  private readonly listener: CameraFrameListener;
  private cameraInput: camera.CameraInput | null = null;
  private previewOutput: camera.PreviewOutput | null = null;
  private photoOutput: camera.PhotoOutput | null = null;
  private session: camera.PhotoSession | null = null;
  private selectedDevice: camera.CameraDevice | null = null;
  private inputErrorHandler: ((error: BusinessError) => void) | null = null;
  private ready: boolean = false;
  private receivingPhoto: boolean = false;
  private releasing: boolean = false;
  private releasePromise: Promise<void> | null = null;

  constructor(context: Context, listener: CameraFrameListener) {
    this.context = context;
    this.listener = listener;
  }

  isReady(): boolean {
    return this.ready;
  }

  async requestPermissionAndStart(surfaceId: string): Promise<void> {
    this.listener.onStatus('正在申请摄像头权限…', false);
    try {
      const manager = abilityAccessCtrl.createAtManager();
      const cameraPermission: Permissions = 'ohos.permission.CAMERA';
      const permissionResult: PermissionRequestResult = await manager.requestPermissionsFromUser(
        this.context, [cameraPermission]);
      if (permissionResult.authResults.length === 0 || permissionResult.authResults[0] !== 0) {
        this.listener.onStatus('摄像头权限被拒绝；控制台其他功能仍可使用。', false);
        return;
      }
      await this.start(surfaceId);
    } catch (error) {
      this.listener.onStatus(this.errorText(error, '摄像头权限申请失败'), false);
    }
  }

  async capture(): Promise<void> {
    if (!this.ready || !this.photoOutput || this.receivingPhoto) {
      return;
    }
    this.receivingPhoto = true;
    try {
      await this.photoOutput.capture();
    } catch (error) {
      this.receivingPhoto = false;
      this.listener.onStatus(this.errorText(error, '摄像头抽帧失败'), this.ready);
    }
  }

  async release(notify: boolean = true): Promise<void> {
    if (this.releasing) {
      if (this.releasePromise) {
        await this.releasePromise;
      }
      return;
    }
    this.releasing = true;
    this.releasePromise = this.releaseResources(notify);
    try {
      await this.releasePromise;
    } finally {
      this.releasePromise = null;
      this.releasing = false;
    }
  }

  private async releaseResources(notify: boolean): Promise<void> {
    this.ready = false;
    this.receivingPhoto = false;
    if (this.photoOutput) {
      try {
        this.photoOutput.off('photoAvailable');
      } catch (error) {
      }
    }
    if (this.cameraInput && this.selectedDevice && this.inputErrorHandler) {
      try {
        this.cameraInput.off('error', this.selectedDevice, this.inputErrorHandler);
      } catch (error) {
      }
    }
    if (this.session) {
      try {
        await this.session.stop();
      } catch (error) {
      }
      try {
        await this.session.release();
      } catch (error) {
      }
    }
    if (this.previewOutput) {
      try {
        await this.previewOutput.release();
      } catch (error) {
      }
    }
    if (this.photoOutput) {
      try {
        await this.photoOutput.release();
      } catch (error) {
      }
    }
    if (this.cameraInput) {
      try {
        await this.cameraInput.close();
      } catch (error) {
      }
    }
    this.session = null;
    this.previewOutput = null;
    this.photoOutput = null;
    this.cameraInput = null;
    this.selectedDevice = null;
    this.inputErrorHandler = null;
    if (notify) {
      this.listener.onStatus('摄像头已释放', false);
    }
  }

  private async start(surfaceId: string): Promise<void> {
    await this.release(false);
    this.listener.onStatus('正在初始化 Camera Kit…', false);
    try {
      const manager: camera.CameraManager = camera.getCameraManager(this.context);
      const devices: Array<camera.CameraDevice> = manager.getSupportedCameras();
      const selected: camera.CameraDevice | undefined = devices.find((device: camera.CameraDevice) =>
        device.cameraPosition === camera.CameraPosition.CAMERA_POSITION_BACK) ?? devices[0];
      if (!selected) {
        throw new Error('设备未提供可用摄像头');
      }
      const capability: camera.CameraOutputCapability = manager.getSupportedOutputCapability(
        selected, camera.SceneMode.NORMAL_PHOTO);
      const previewProfile: camera.Profile | undefined = this.selectPreviewProfile(capability.previewProfiles);
      const photoProfile: camera.Profile | undefined = this.selectPhotoProfile(capability.photoProfiles);
      if (!previewProfile || !photoProfile) {
        throw new Error('摄像头不支持预览或 JPEG 拍照输出');
      }
      this.cameraInput = manager.createCameraInput(selected);
      this.selectedDevice = selected;
      this.inputErrorHandler = (inputError: BusinessError) => {
        this.ready = false;
        this.receivingPhoto = false;
        this.listener.onStatus(
          `摄像头被系统中断或占用（${inputError.code.toString()}）；请释放占用后重试。`,
          false);
        setTimeout(() => {
          void this.release(false);
        }, 0);
      };
      this.cameraInput.on('error', selected, this.inputErrorHandler);
      await this.cameraInput.open();
      this.previewOutput = manager.createPreviewOutput(previewProfile, surfaceId);
      this.photoOutput = manager.createPhotoOutput(photoProfile);
      this.photoOutput.on('photoAvailable', (error: BusinessError, photo: camera.Photo) => {
        this.handlePhoto(error, photo);
      });
      this.session = manager.createSession<camera.PhotoSession>(camera.SceneMode.NORMAL_PHOTO);
      this.session.beginConfig();
      this.session.addInput(this.cameraInput);
      this.session.addOutput(this.previewOutput);
      this.session.addOutput(this.photoOutput);
      await this.session.commitConfig();
      await this.session.start();
      this.ready = true;
      this.listener.onStatus(
        `Camera Kit 已就绪 · JPEG ${photoProfile.size.width}×${photoProfile.size.height}`,
        true);
    } catch (error) {
      const message: string = this.errorText(error, 'Camera Kit 初始化失败');
      await this.release(false);
      this.listener.onStatus(message, false);
    }
  }

  private async handlePhoto(error: BusinessError, photo: camera.Photo): Promise<void> {
    try {
      if (error) {
        this.listener.onStatus(`读取摄像头帧失败（${error.code.toString()}）`, this.ready);
        return;
      }
      const component: image.Component = await photo.main.getComponent(image.ComponentType.JPEG);
      this.listener.onFrame(component.byteBuffer);
    } catch (readError) {
      this.listener.onStatus(this.errorText(readError, 'JPEG 抽帧失败'), this.ready);
    } finally {
      this.receivingPhoto = false;
      try {
        await photo.release();
      } catch (releaseError) {
      }
    }
  }

  private selectPreviewProfile(profiles: Array<camera.Profile>): camera.Profile | undefined {
    return profiles.find((profile: camera.Profile) =>
      profile.size.width >= 1280 && profile.size.width <= 1920) ?? profiles[0];
  }

  private selectPhotoProfile(profiles: Array<camera.Profile>): camera.Profile | undefined {
    const jpegProfiles: Array<camera.Profile> = profiles.filter((profile: camera.Profile) =>
      profile.format === camera.CameraFormat.CAMERA_FORMAT_JPEG);
    return jpegProfiles.find((profile: camera.Profile) =>
      profile.size.width >= 1280 && profile.size.width <= 1920) ?? jpegProfiles[0];
  }

  private errorText(error: Object, fallback: string): string {
    if (error instanceof Error && error.message.length > 0) {
      return error.message;
    }
    return fallback;
  }
}
