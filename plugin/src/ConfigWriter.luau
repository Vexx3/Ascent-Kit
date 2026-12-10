const ScriptEditorService = game:GetService("ScriptEditorService")

const ConfigModules = require("@Plugin/ConfigModules")

const ConfigWriter = {}

function ConfigWriter.sourceOf(module: ModuleScript): string
	const ok, source = pcall(function()
		return ScriptEditorService:GetEditorSource(module)
	end)
	if ok and type(source) == "string" then
		return source
	end
	return module.Source
end

function ConfigWriter.editAsync(
	name: string,
	edit: (string) -> (string?, string?)
): (boolean, string?)
	const module = ConfigModules.find(name)
	if module == nil then
		return false, `This place has no Config > {name} to write to.`
	end

	local failure: string? = nil
	local written: string? = nil
	const ok, err = pcall(function()
		ScriptEditorService:UpdateSourceAsync(module, function(old: string): string
			const updated, why = edit(old)
			-- Studio can retry against a newer editor revision.
			written = updated
			failure = if updated == nil then why else nil
			return updated or old
		end)
	end)

	const packaged = ConfigModules.packageLink() ~= nil
	if not ok or (failure == nil and ConfigWriter.sourceOf(module) ~= written) then
		if packaged then
			return false,
				"Config is a package, so its scripts are locked. Open any Config script, click "
					.. "the link at the top to unlock it, and try again."
		end
		return false,
			if ok
				then `Studio didn't save the change to Config > {name}. Try again.`
				else `Studio wouldn't let the plugin edit Config > {name} ({tostring(err)}).`
	end
	if failure ~= nil then
		return false, failure
	end
	ConfigModules.forget()
	return true, nil
end

function ConfigWriter.said(message: string): string
	if ConfigModules.packageLink() == nil then
		return message
	end
	return `{message} Config is a package, so right-click it and choose Publish to Package `
		.. "to send this to your other places."
end

return ConfigWriter
