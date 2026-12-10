import { Plugin } from "@opencode/plugin/tui";

export default Plugin.define({
  id: "compaction-notification",
  setup(context) {
    return context.data.on("session.compaction.started", ({ data }) => {
      context.ui.toast.show({
        title: "Compacting context",
        message: "Older context is being summarized to keep this session focused.",
        variant: "info",
        duration: 6000,
        sessionID: data.sessionID,
      });
    });
  },
});
