--!strict
--!optimize 2

-- WinColorPick and the parts of it this example reuses. The package itself only returns the
-- picker, so the parts are required from where Wally puts them: when updating WinColorPick in
-- wally.toml, update the version in these paths too (nothing else in the example has it).

return table.freeze({
	Picker = require(`../../DevPackages/WinColorPick`),

	Input = require(`../../DevPackages/_Index/coffilhg_wincolorpick@0.0.1/wincolorpick/Components/Input`),
	InputString = require(`../../DevPackages/_Index/coffilhg_wincolorpick@0.0.1/wincolorpick/Components/InputString`),
	UIPadding = require(`../../DevPackages/_Index/coffilhg_wincolorpick@0.0.1/wincolorpick/Components/UIPadding`),

	Style = require(`../../DevPackages/_Index/coffilhg_wincolorpick@0.0.1/wincolorpick/Style`),
})
