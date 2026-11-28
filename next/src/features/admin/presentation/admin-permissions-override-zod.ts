import { z } from "zod";
import { ADMIN_SYNC_SECTIONS } from "../domain/permissions";

const accessLevelSchema = z.enum(["none", "view", "edit"]);

const syncSectionSchema = z.object({
  page: accessLevelSchema.optional(),
  viewSources: z.boolean().optional(),
  viewRuns: z.boolean().optional(),
  triggerSync: z.boolean().optional(),
});

/** POST·PATCH body 의 permissionsOverride JSON 검증 */
export const adminPermissionsOverrideSchema = z
  .object({
    dashboard: accessLevelSchema.optional(),
    passwordSelf: accessLevelSchema.optional(),
    accounts: z
      .object({
        page: accessLevelSchema.optional(),
        create: z.boolean().optional(),
        fields: z
          .object({
            loginId: accessLevelSchema.optional(),
            password: accessLevelSchema.optional(),
            role: accessLevelSchema.optional(),
            disabled: accessLevelSchema.optional(),
            permissions: accessLevelSchema.optional(),
            resetPassword: accessLevelSchema.optional(),
          })
          .optional(),
      })
      .optional(),
    sync: z
      .partialRecord(z.enum(ADMIN_SYNC_SECTIONS), syncSectionSchema)
      .optional(),
  })
  .nullable()
  .optional();