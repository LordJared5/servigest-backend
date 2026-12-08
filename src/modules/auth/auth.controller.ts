/**
 * apps/api/src/modules/auth/auth.controller.ts
 * implementa el módulo auth (API Express/Prisma).
 *
 * Los bloques internos se documentan con comentarios para facilitar su lectura.
 */

import { Request, Response, NextFunction } from 'express';
import { ServicioAutenticacion } from './auth.service.ts';
import {
  esquemaCambiarContrasena,
  esquemaOlvidarContrasena,
  esquemaInicioSesion,
  esquemaRestablecerContrasena,
  esquemaActualizarPerfil,
} from '@servigest/shared';

/**
 * Opciones de la cookie del refresh token.
 *
 * En producción el frontend (Vercel) y la API (Render) viven en dominios
 * distintos, así que la cookie se envía en peticiones cross-site y necesita
 * `SameSite=None` (obligatoriamente junto a `Secure`). En local se mantiene
 * `Lax`, que funciona sin HTTPS. Se puede sobrescribir con COOKIE_SAMESITE.
 */
function opcionesCookieRefresco() {
  const produccion = process.env.NODE_ENV === 'production';
  const configurado = process.env.COOKIE_SAMESITE?.toLowerCase();
  const sameSite =
    configurado === 'strict' || configurado === 'lax' || configurado === 'none'
      ? configurado
      : produccion
        ? 'none'
        : 'lax';

  return {
    httpOnly: true,
    secure: produccion,
    sameSite,
    path: '/api/auth',
    maxAge: 7 * 24 * 60 * 60 * 1000, // 7 días
  } as const;
}

/**
 * Elimina la cookie del refresh token usando los mismos atributos con los
 * que se creó (si no coinciden, algunos navegadores no la borran).
 */
function limpiarCookieRefresco(res: Response): void {
  const { maxAge, ...opciones } = opcionesCookieRefresco();
  void maxAge;
  res.clearCookie('refresh_token', opciones);
}

/**
 * Representa autenticacion del módulo auth.controller.
 */
export class ControladorAutenticacion {
  constructor(private readonly authService: ServicioAutenticacion) {}

  public iniciarSesion = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    // Bloque con manejo controlado de errores.
    try {
      const validated = esquemaInicioSesion.parse(req.body);
      const result = await this.authService.iniciarSesion(validated.email, validated.password);

      // Cookie segura para Refresh Token (NFR-SEG-02 / ADR-003)
      res.cookie('refresh_token', result.refreshToken, opcionesCookieRefresco());

      res.status(200).json({
        data: {
          accessToken: result.accessToken,
          expiresIn: result.expiresIn,
          user: result.user,
        },
      });
    } catch (err) {
      next(err);
    }
  };

  public refrescar = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    // Bloque con manejo controlado de errores.
    try {
      const rawToken = req.cookies?.refresh_token;
      const result = await this.authService.refrescar(rawToken);

      // Rotación de cookie
      res.cookie('refresh_token', result.refreshToken, opcionesCookieRefresco());

      res.status(200).json({
        data: {
          accessToken: result.accessToken,
          expiresIn: result.expiresIn,
        },
      });
    } catch (err) {
      next(err);
    }
  };

  public cerrarSesion = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    // Bloque con manejo controlado de errores.
    try {
      const rawToken = req.cookies?.refresh_token;
      await this.authService.cerrarSesion(rawToken);

      limpiarCookieRefresco(res);
      res.status(204).send();
    } catch (err) {
      next(err);
    }
  };

  public me = async (_req: Request, res: Response, next: NextFunction): Promise<void> => {
    // Bloque con manejo controlado de errores.
    try {
      const currentUser = res.locals.user;
      const user = await this.authService.obtenerPerfil(currentUser.id);
      res.status(200).json({ data: this.toProfile(user) });
    } catch (err) {
      next(err);
    }
  };

  public updateMe = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    // Bloque con manejo controlado de errores.
    try {
      const currentUser = res.locals.user;
      const input = esquemaActualizarPerfil.parse(req.body);
      const user = await this.authService.actualizarPerfil(currentUser.id, input);
      res.status(200).json({ data: this.toProfile(user) });
    } catch (err) {
      next(err);
    }
  };

  public cambiarContrasena = async (
    req: Request,
    res: Response,
    next: NextFunction
  ): Promise<void> => {
    // Bloque con manejo controlado de errores.
    try {
      const currentUser = res.locals.user;
      const input = esquemaCambiarContrasena.parse(req.body);
      await this.authService.cambiarContrasena(
        currentUser.id,
        input.currentPassword,
        input.newPassword
      );
      limpiarCookieRefresco(res);
      res.status(204).send();
    } catch (err) {
      next(err);
    }
  };

  public olvidarContrasena = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    // Bloque con manejo controlado de errores.
    try {
      const input = esquemaOlvidarContrasena.parse(req.body);
      await this.authService.olvidarContrasena(input.email);
      res.status(202).json({
        data: { message: 'Si el correo existe, se enviaron instrucciones.' },
      });
    } catch (err) {
      next(err);
    }
  };

  public restablecerContrasena = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    // Bloque con manejo controlado de errores.
    try {
      const input = esquemaRestablecerContrasena.parse(req.body);
      await this.authService.restablecerContrasena(input.token, input.newPassword);
      res.status(200).json({ data: { message: 'Contraseña actualizada correctamente.' } });
    } catch (err) {
      next(err);
    }
  };

  /**
   * Realiza la operación profile en auth.controller.
   * @param user - Valor de user.
   */
  private toProfile(user: {
    id: string;
    email: string;
    fullName: string;
    role: string;
    phone?: string | null;
    clientId: string | null;
    mustChangePassword: boolean;
  }) {
    return {
      id: user.id,
      email: user.email,
      fullName: user.fullName,
      role: user.role,
      phone: user.phone ?? null,
      clientId: user.clientId ?? null,
      mustChangePassword: user.mustChangePassword,
    };
  }
}
