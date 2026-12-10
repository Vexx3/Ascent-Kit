const DiscordPresence = require("@Client/DiscordPresence")
const RingSelectController = require("@Client/RingSelect/RingSelectController")

task.spawn(DiscordPresence.startAsync, "RingSelect")
RingSelectController.startAsync()
