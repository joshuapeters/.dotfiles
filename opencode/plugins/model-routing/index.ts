import { Plugin } from "@opencode/plugin";
import type modelSettings from "../../models.json";

type ModelSettings = typeof modelSettings;
type Tier = Exclude<keyof ModelSettings, "roles" | "localRoles">;

function resolveModel(models: ModelSettings, tier: string) {
  const selector = models[tier as Tier];
  if (typeof selector !== "string") throw new Error(`Unknown model tier: ${tier}`);

  const separator = selector.indexOf("/");
  if (separator <= 0 || separator === selector.length - 1) {
    throw new Error(`Expected provider/model for tier ${tier}: ${selector}`);
  }

  return { providerID: selector.slice(0, separator), id: selector.slice(separator + 1) };
}

export default Plugin.define({
  id: "model-routing",
  async setup(context) {
    const models: ModelSettings = await Bun.file(
      new URL("../../models.json", import.meta.url),
    ).json();
    const { default: defaultTier, ...agentTiers } = models.roles;
    const defaultModel = resolveModel(models, defaultTier);
    const selectedTiers =
      context.options.localRoles === true ? { ...agentTiers, ...models.localRoles } : agentTiers;
    const agentModels = Object.entries(selectedTiers).map(
      ([agentID, tier]) => [agentID, resolveModel(models, tier)] as const,
    );

    await context.model.transform((editor) => {
      const model = editor.get(defaultModel.providerID, defaultModel.id);
      if (model?.enabled) editor.default.set(defaultModel.providerID, defaultModel.id);
    });

    await context.agent.transform((editor) => {
      agentModels.forEach(([agentID, model]) => {
        editor.update(agentID, (agent) => {
          agent.model = model;
        });
      });
    });
  },
});
