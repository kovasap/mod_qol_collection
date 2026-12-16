"use strict";

var QoLCollection = {
	ID: "mod_qol_collection",
	Hooks: {},
	ActiveAbilityBar: null,
	ActiveActionList: null,
	ActiveTacticalScreen: null,
	HideTurnOrderBar: true,
	CharacterRects: []
};

// Hardened-style multi-stop color interpolation (5% red -> 33% orange -> 66% yellow -> 95% green).
// Friendly-fire AOE targets use a distinct warning crimson.
QoLCollection.getHitchanceColor = function( _hitchance, _isAlly )
{
	if (_isAlly === true)
		return 'rgb(255, 70, 70)';

	var colors = [
		{ stop: 5,  r: 255, g: 30,  b: 0 },
		{ stop: 33, r: 255, g: 132, b: 0 },
		{ stop: 66, r: 255, g: 234, b: 0 },
		{ stop: 95, r: 50,  g: 200, b: 0 }
	];

	if (_hitchance <= colors[0].stop)
		return 'rgb(' + colors[0].r + ',' + colors[0].g + ',' + colors[0].b + ')';

	for (var i = 0; i < colors.length - 1; ++i)
	{
		var c1 = colors[i];
		var c2 = colors[i + 1];
		if (_hitchance >= c1.stop && _hitchance <= c2.stop)
		{
			var t = (_hitchance - c1.stop) / (c2.stop - c1.stop);
			var r = Math.round(c1.r + (c2.r - c1.r) * t);
			var g = Math.round(c1.g + (c2.g - c1.g) * t);
			var b = Math.round(c1.b + (c2.b - c1.b) * t);
			return 'rgb(' + r + ',' + g + ',' + b + ')';
		}
	}

	var last = colors[colors.length - 1];
	return 'rgb(' + last.r + ',' + last.g + ',' + last.b + ')';
};

// Distinct readable scale for kill-chance-on-hit: muted grey at 0%, warm amber -> crimson -> lethal gold at 100%
QoLCollection.getKillChanceColor = function( _killChance )
{
	if (_killChance <= 0)
		return 'rgb(155, 150, 142)';

	if (_killChance >= 100)
		return 'rgb(255, 224, 96)';

	var colors = [
		{ stop: 1,   r: 220, g: 165, b: 105 },
		{ stop: 50,  r: 255, g: 120, b: 65 },
		{ stop: 99,  r: 255, g: 75,  b: 75 }
	];

	for (var i = 0; i < colors.length - 1; ++i)
	{
		var c1 = colors[i];
		var c2 = colors[i + 1];
		if (_killChance >= c1.stop && _killChance <= c2.stop)
		{
			var t = (_killChance - c1.stop) / (c2.stop - c1.stop);
			var r = Math.round(c1.r + (c2.r - c1.r) * t);
			var g = Math.round(c1.g + (c2.g - c1.g) * t);
			var b = Math.round(c1.b + (c2.b - c1.b) * t);
			return 'rgb(' + r + ',' + g + ',' + b + ')';
		}
	}

	return 'rgb(255, 75, 75)';
};

QoLCollection.getTooltipModule = function()
{
	if (typeof Screens === 'undefined' || Screens.Tooltip === null || Screens.Tooltip === undefined || !Screens.Tooltip.isConnected())
		return null;

	return Screens.Tooltip.getModule('TooltipModule');
};

QoLCollection.hideTooltip = function()
{
	var tooltip = QoLCollection.getTooltipModule();
	if (tooltip !== null)
		tooltip.hideTooltip();
};

// Geometry & non-overlapping placement utilities
QoLCollection.Layout = {
	overlapArea: function( _a, _b, _pad )
	{
		var pad = _pad || 0;
		var x1 = Math.max(_a.left, _b.left - pad);
		var y1 = Math.max(_a.top, _b.top - pad);
		var x2 = Math.min(_a.left + _a.width, _b.left + _b.width + pad);
		var y2 = Math.min(_a.top + _a.height, _b.top + _b.height + pad);
		if (x2 <= x1 || y2 <= y1)
			return 0;
		return (x2 - x1) * (y2 - y1);
	},

	clampRect: function( _rect, _minX, _minY, _maxX, _maxY )
	{
		if (_rect.left < _minX)
			_rect.left = _minX;
		else if (_rect.left + _rect.width > _maxX)
			_rect.left = Math.max(_minX, _maxX - _rect.width);

		if (_rect.top < _minY)
			_rect.top = _minY;
		else if (_rect.top + _rect.height > _maxY)
			_rect.top = Math.max(_minY, _maxY - _rect.height);
	},

	// Separate an array of menu boxes { left, top, width, height, idealLeft, idealTop, locked }
	// so no two ability menus overlap while staying as close as possible to their anchors.
	separateBoxes: function( _boxes, _pad, _minX, _minY, _maxX, _maxY )
	{
		var n = _boxes.length;
		if (n <= 1)
			return;

		var maxPasses = 24;
		for (var pass = 0; pass < maxPasses; ++pass)
		{
			var moved = false;
			for (var i = 0; i < n; ++i)
			{
				var a = _boxes[i];
				for (var j = i + 1; j < n; ++j)
				{
					var b = _boxes[j];

					var aCx = a.left + a.width / 2;
					var aCy = a.top + a.height / 2;
					var bCx = b.left + b.width / 2;
					var bCy = b.top + b.height / 2;

					var halfW = (a.width + b.width) / 2 + _pad;
					var halfH = (a.height + b.height) / 2 + _pad;

					var dx = bCx - aCx;
					var dy = bCy - aCy;
					var overlapX = halfW - Math.abs(dx);
					var overlapY = halfH - Math.abs(dy);

					if (overlapX <= 0 || overlapY <= 0)
						continue;

					moved = true;

					// Weight movement so locked (hovered) menus stay stationary and higher-priority
					// menus (earlier in _boxes) move less than lower-priority ones.
					var ratioA, ratioB;
					if (a.locked && !b.locked)
					{
						ratioA = 0.0;
						ratioB = 1.0;
					}
					else if (!a.locked && b.locked)
					{
						ratioA = 1.0;
						ratioB = 0.0;
					}
					else
					{
						ratioA = 0.35;
						ratioB = 0.65;
					}

					if (overlapY <= overlapX)
					{
						var dirY = dy >= 0 ? 1 : -1;
						if (Math.abs(dy) < 0.5)
							dirY = (b.idealTop >= a.idealTop) ? 1 : -1;

						a.top -= dirY * overlapY * ratioA;
						b.top += dirY * overlapY * ratioB;
					}
					else
					{
						var dirX = dx >= 0 ? 1 : -1;
						if (Math.abs(dx) < 0.5)
							dirX = (b.idealLeft >= a.idealLeft) ? 1 : -1;

						a.left -= dirX * overlapX * ratioA;
						b.left += dirX * overlapX * ratioB;
					}

					QoLCollection.Layout.clampRect(a, _minX, _minY, _maxX, _maxY);
					QoLCollection.Layout.clampRect(b, _minX, _minY, _maxX, _maxY);
				}
			}

			if (!moved)
				break;
		}

		// Final edge-escape pass: if clamping against a screen edge left a pair still overlapping,
		// try flipping the movable menu to the opposite side of the blocking menu.
		for (var i2 = 0; i2 < n; ++i2)
		{
			var a2 = _boxes[i2];
			for (var j2 = i2 + 1; j2 < n; ++j2)
			{
				var b2 = _boxes[j2];
				if (QoLCollection.Layout.overlapArea(a2, b2, _pad) <= 0)
					continue;

				var target = b2.locked && !a2.locked ? a2 : b2;
				var blocker = (target === b2) ? a2 : b2;
				var candidates = [
					{ left: target.left, top: blocker.top - target.height - _pad },
					{ left: target.left, top: blocker.top + blocker.height + _pad },
					{ left: blocker.left + blocker.width + _pad, top: target.top },
					{ left: blocker.left - target.width - _pad, top: target.top }
				];

				var bestCand = null;
				var bestScore = Infinity;
				for (var c = 0; c < candidates.length; ++c)
				{
					var cand = {
						left: candidates[c].left,
						top: candidates[c].top,
						width: target.width,
						height: target.height
					};
					QoLCollection.Layout.clampRect(cand, _minX, _minY, _maxX, _maxY);

					var area = 0;
					for (var k = 0; k < n; ++k)
					{
						if (_boxes[k] !== target)
							area += QoLCollection.Layout.overlapArea(cand, _boxes[k], _pad);
					}
					var dist = Math.abs(cand.left - target.idealLeft) + Math.abs(cand.top - target.idealTop);
					var score = area * 10000 + dist;
					if (score < bestScore)
					{
						bestScore = score;
						bestCand = cand;
					}
				}

				if (bestCand !== null)
				{
					target.left = bestCand.left;
					target.top = bestCand.top;
				}
			}
		}
	},

	// Move a tooltip rect so it does not overlap any visible ability menu rects (and avoids cursor/anchor).
	findNonOverlappingTooltipPos: function( _origRect, _anchorRect, _menuRects, _viewW, _viewH )
	{
		var pad = 8;
		var margin = 8;
		var w = _origRect.width;
		var h = _origRect.height;

		if (_menuRects === null || _menuRects.length === 0)
			return null;

		var totalArea = function( _left, _top )
		{
			var r = { left: _left, top: _top, width: w, height: h };
			var sum = 0;
			for (var i = 0; i < _menuRects.length; ++i)
			{
				sum += QoLCollection.Layout.overlapArea(r, _menuRects[i], pad);
			}
			return sum;
		};

		// Already clear of all ability menus
		if (totalArea(_origRect.left, _origRect.top) === 0)
			return null;

		var candidates = [];
		var addCand = function( _l, _t )
		{
			var r = { left: _l, top: _t, width: w, height: h };
			QoLCollection.Layout.clampRect(r, margin, margin, _viewW - margin, _viewH - margin);
			candidates.push(r);
		};

		// Candidates around the anchor (hovered button or cursor point)
		if (_anchorRect !== null && _anchorRect !== undefined)
		{
			var aL = _anchorRect.left;
			var aT = _anchorRect.top;
			var aR = aL + _anchorRect.width;
			var aB = aT + _anchorRect.height;
			var aCx = aL + _anchorRect.width / 2;
			var aCy = aT + _anchorRect.height / 2;

			addCand(aCx - w / 2, aT - h - pad);
			addCand(aCx - w / 2, aB + pad);
			addCand(aR + pad, aCy - h / 2);
			addCand(aL - w - pad, aCy - h / 2);
			addCand(aR + pad, aT);
			addCand(aL - w - pad, aT);
			addCand(aR + pad, aB - h);
			addCand(aL - w - pad, aB - h);
		}

		// Candidates pushed cleanly past each blocking ability menu, plus past the union of overlapping menus
		var unionL = Infinity, unionT = Infinity, unionR = -Infinity, unionB = -Infinity;
		var hasBlocker = false;
		for (var i = 0; i < _menuRects.length; ++i)
		{
			var m = _menuRects[i];
			var mL = m.left;
			var mT = m.top;
			var mR = m.left + m.width;
			var mB = m.top + m.height;

			addCand(_origRect.left, mT - h - pad);
			addCand(_origRect.left, mB + pad);
			addCand(mR + pad, _origRect.top);
			addCand(mL - w - pad, _origRect.top);
			addCand(mR + pad, mT);
			addCand(mL - w - pad, mT);
			addCand(mR + pad, mB - h);
			addCand(mL - w - pad, mB - h);
			addCand(mL + m.width / 2 - w / 2, mT - h - pad);
			addCand(mL + m.width / 2 - w / 2, mB + pad);

			if (QoLCollection.Layout.overlapArea(_origRect, m, pad) > 0)
			{
				hasBlocker = true;
				if (mL < unionL) unionL = mL;
				if (mT < unionT) unionT = mT;
				if (mR > unionR) unionR = mR;
				if (mB > unionB) unionB = mB;
			}
		}

		if (hasBlocker)
		{
			addCand(_origRect.left, unionT - h - pad);
			addCand(_origRect.left, unionB + pad);
			addCand(unionR + pad, _origRect.top);
			addCand(unionL - w - pad, _origRect.top);
			addCand(unionR + pad, unionT);
			addCand(unionL - w - pad, unionT);
			addCand(unionR + pad, unionB - h);
			addCand(unionL - w - pad, unionB - h);
		}

		// Screen corner fallbacks so even dense clusters can find clean open space
		addCand(margin, 70);
		addCand(_viewW - w - margin, 70);
		addCand(margin, _viewH - h - 180);
		addCand(_viewW - w - margin, _viewH - h - 180);

		var best = null;
		var bestScore = Infinity;

		for (var c = 0; c < candidates.length; ++c)
		{
			var cand = candidates[c];
			var menuArea = totalArea(cand.left, cand.top);
			var anchorPenalty = 0;
			if (_anchorRect !== null && _anchorRect !== undefined)
			{
				anchorPenalty = QoLCollection.Layout.overlapArea(cand, _anchorRect, 2);
			}
			var dist = Math.abs(cand.left - _origRect.left) + Math.abs(cand.top - _origRect.top);
			var score = menuArea * 100000 + anchorPenalty * 1000 + dist;

			if (score < bestScore)
			{
				bestScore = score;
				best = cand;
			}
		}

		return best;
	},

	// Place a battlefield character/ability hover tooltip far to the left of the battlefield,
	// lower down and strictly clear of the combat log (collapsed or expanded), while avoiding
	// visible characters and ability menus whenever possible.
	findFarLeftTooltipPos: function( _tipW, _tipH, _anchorRect, _menuRects, _charRects, _viewW, _viewH, _combatLogRect )
	{
		var margin = 10;
		var menuPad = 8;
		var charPad = 6;
		var logPad = 10;
		var minX = margin;
		var maxX = Math.max(minX, _viewW - _tipW - margin);
		var globalMinY = margin;
		var maxY = Math.max(globalMinY, _viewH - _tipH - margin);

		var logRect = (_combatLogRect !== null && _combatLogRect !== undefined) ? _combatLogRect : null;
		var belowLogY = (logRect !== null) ? (logRect.top + logRect.height + logPad) : 65;
		var rightOfLogX = (logRect !== null) ? (logRect.left + logRect.width + logPad) : (minX + 360);

		// Prefer docking lower on the left side, always below the combat log when space permits
		var preferredTop = Math.min(maxY, Math.max(belowLogY, Math.round(_viewH * 0.45)));

		var menus = _menuRects || [];
		var chars = _charRects || [];

		var candidates = [];
		var addCand = function( _l, _t )
		{
			var r = { left: _l, top: _t, width: _tipW, height: _tipH };
			QoLCollection.Layout.clampRect(r, minX, globalMinY, _viewW - margin, _viewH - margin);
			candidates.push(r);
		};

		var addColumnSweep = function( _x, _yStart, _yEnd, _step )
		{
			var yStart = Math.max(globalMinY, Math.min(_yStart, maxY));
			var yEnd = Math.max(yStart, Math.min(_yEnd, maxY));
			addCand(_x, yStart);
			addCand(_x, yEnd);
			addCand(_x, (yStart + yEnd) / 2);
			for (var y = yStart; y <= yEnd; y += _step)
			{
				addCand(_x, y);
			}
		};

		// 1. Primary far-left column sweep strictly below the combat log
		var leftColStartY = Math.min(maxY, belowLogY);
		addColumnSweep(minX, leftColStartY, maxY, 24);
		addCand(minX, preferredTop);
		addCand(minX, maxY);

		// Snap cleanly above/below characters & menus that touch the far-left strip (staying below combat log)
		var i, r;
		for (i = 0; i < chars.length; ++i)
		{
			r = chars[i];
			if (r.left < minX + _tipW + charPad)
			{
				if (r.top - _tipH - charPad >= belowLogY)
					addCand(minX, r.top - _tipH - charPad);
				addCand(minX, Math.max(belowLogY, r.top + r.height + charPad));
			}
		}
		for (i = 0; i < menus.length; ++i)
		{
			r = menus[i];
			if (r.left < minX + _tipW + menuPad)
			{
				if (r.top - _tipH - menuPad >= belowLogY)
					addCand(minX, r.top - _tipH - menuPad);
				addCand(minX, Math.max(belowLogY, r.top + r.height + menuPad));
			}
		}

		// 2. Slightly shifted left-side columns below the combat log (if far-left edge is blocked)
		var maxInwardX = Math.min(maxX, 260);
		for (var ix = minX + 48; ix <= maxInwardX; ix += 48)
		{
			addColumnSweep(ix, leftColStartY, maxY, 48);
		}

		// 3. Column immediately to the right of the combat log (used if a very tall tooltip cannot fit below an expanded log)
		if (rightOfLogX <= maxX)
		{
			addColumnSweep(rightOfLogX, Math.min(maxY, 65), maxY, 36);
		}

		// 4. Far-right fallback column (only chosen if left side overlaps combat log / characters / menus)
		if (maxX > minX + 40)
		{
			addColumnSweep(maxX, Math.min(maxY, 65), maxY, 48);
		}

		var best = null;
		var bestScore = Infinity;

		for (var c = 0; c < candidates.length; ++c)
		{
			var cand = candidates[c];

			var logArea = (logRect !== null) ? QoLCollection.Layout.overlapArea(cand, logRect, logPad) : 0;

			var menuArea = 0;
			for (i = 0; i < menus.length; ++i)
				menuArea += QoLCollection.Layout.overlapArea(cand, menus[i], menuPad);

			var charArea = 0;
			for (i = 0; i < chars.length; ++i)
				charArea += QoLCollection.Layout.overlapArea(cand, chars[i], charPad);

			var anchorArea = 0;
			if (_anchorRect !== null && _anchorRect !== undefined)
				anchorArea = QoLCollection.Layout.overlapArea(cand, _anchorRect, 4);

			var xPenalty = Math.max(0, cand.left - minX) * 2.0;
			var yPenalty = Math.abs(cand.top - preferredTop) * 0.15;

			var score = logArea * 2000000 + menuArea * 1000000 + charArea * 10000 + anchorArea * 5000 + xPenalty + yPenalty;
			if (score < bestScore)
			{
				bestScore = score;
				best = cand;
			}
		}

		return best;
	},

	// Dynamically position a floating ability menu near its anchor so it avoids overlapping
	// any visible characters on the tactical map as well as already-placed ability menus.
	findNonOverlappingMenuPos: function( _box, _placedBoxes, _charRects, _minX, _minY, _maxX, _maxY, _bottomSafeY )
	{
		var menuPad = 4;
		var charPad = 4;
		var w = _box.width;
		var h = _box.height;
		var chars = _charRects || [];
		var placed = _placedBoxes || [];

		var scoreCand = function( _l, _t )
		{
			var r = { left: _l, top: _t, width: w, height: h };
			QoLCollection.Layout.clampRect(r, _minX, _minY, _maxX, _maxY);

			var menuArea = 0;
			var i;
			for (i = 0; i < placed.length; ++i)
				menuArea += QoLCollection.Layout.overlapArea(r, placed[i], menuPad);

			var charArea = 0;
			for (i = 0; i < chars.length; ++i)
				charArea += QoLCollection.Layout.overlapArea(r, chars[i], charPad);

			var hudOverflow = Math.max(0, (r.top + h) - _bottomSafeY);
			var dx = r.left - _box.idealLeft;
			var dy = r.top - _box.idealTop;
			var dist = Math.sqrt(dx * dx + dy * dy);

			return {
				left: r.left,
				top: r.top,
				score: menuArea * 1000000 + charArea * 100000 + hudOverflow * 25 + dist
			};
		};

		var best = scoreCand(_box.idealLeft, _box.idealTop);
		if (best.score < 1)
			return best;

		var tryCand = function( _l, _t )
		{
			var res = scoreCand(_l, _t);
			if (res.score < best.score)
				best = res;
		};

		var cx = _box.tileX;
		var cy = _box.tileY;

		// 1. Cardinal & diagonal positions around the anchor tile
		var radii = [48, 86, 128, 175, 230];
		var dirs = [
			[0, 1], [0, -1], [1, 0], [-1, 0],
			[1, 1], [-1, 1], [1, -1], [-1, -1],
			[0.5, 1], [-0.5, 1], [0.5, -1], [-0.5, -1],
			[1, 0.5], [-1, 0.5], [1, -0.5], [-1, -0.5]
		];
		var rIdx, dIdx, rad;
		for (rIdx = 0; rIdx < radii.length; ++rIdx)
		{
			rad = radii[rIdx];
			for (dIdx = 0; dIdx < dirs.length; ++dIdx)
			{
				tryCand(cx + dirs[dIdx][0] * rad - w / 2, cy + dirs[dIdx][1] * rad - h / 2);
			}
		}

		// 2. Snap cleanly outside the 4 edges of nearby characters & already-placed menus
		var i, obs;
		for (i = 0; i < chars.length; ++i)
		{
			obs = chars[i];
			if (Math.abs((obs.left + obs.width / 2) - cx) > 320 || Math.abs((obs.top + obs.height / 2) - cy) > 320)
				continue;

			tryCand(obs.left + obs.width / 2 - w / 2, obs.top + obs.height + charPad);
			tryCand(obs.left + obs.width / 2 - w / 2, obs.top - h - charPad);
			tryCand(obs.left + obs.width + charPad, obs.top + obs.height / 2 - h / 2);
			tryCand(obs.left - w - charPad, obs.top + obs.height / 2 - h / 2);
			tryCand(obs.left + obs.width + charPad, obs.top);
			tryCand(obs.left - w - charPad, obs.top);
			tryCand(obs.left + obs.width + charPad, obs.top + obs.height - h);
			tryCand(obs.left - w - charPad, obs.top + obs.height - h);
		}

		for (i = 0; i < placed.length; ++i)
		{
			obs = placed[i];
			if (Math.abs((obs.left + obs.width / 2) - cx) > 360 || Math.abs((obs.top + obs.height / 2) - cy) > 360)
				continue;

			tryCand(obs.left, obs.top + obs.height + menuPad);
			tryCand(obs.left, obs.top - h - menuPad);
			tryCand(obs.left + obs.width + menuPad, obs.top);
			tryCand(obs.left - w - menuPad, obs.top);
		}

		return best;
	},

	// Position the Action List menu next to _activeRect without overlapping _activeRect
	// or any viable target in _avoidRects. Non-target characters in _otherCharRects may be
	// overlapped freely when needed to stay close to the active character and clear of targets.
	findActionListPos: function( _panelW, _panelH, _activeRect, _avoidRects, _otherCharRects, _combatLogRect, _viewW, _viewH )
	{
		var margin = 10;
		var pad = 8;
		var logPad = 10;
		var bottomSafeY = _viewH - 165;
		var minX = margin;
		var minY = margin;
		var maxX = Math.max(minX, _viewW - margin);
		var maxY = Math.max(minY, _viewH - margin);

		var avoid = _avoidRects || [];
		var others = _otherCharRects || [];
		var logRect = (_combatLogRect !== null && _combatLogRect !== undefined) ? _combatLogRect : null;
		var act = _activeRect || { left: _viewW / 2 - 48, top: _viewH / 2 - 60, width: 96, height: 120 };
		var actCx = act.left + act.width / 2;
		var actCy = act.top + act.height / 2;

		var scoreCand = function( _l, _t )
		{
			var r = { left: _l, top: _t, width: _panelW, height: _panelH };
			QoLCollection.Layout.clampRect(r, minX, minY, maxX, maxY);

			var activeArea = QoLCollection.Layout.overlapArea(r, act, pad);

			var avoidArea = 0;
			var i;
			for (i = 0; i < avoid.length; ++i)
			{
				avoidArea += QoLCollection.Layout.overlapArea(r, avoid[i], pad);
			}

			var logArea = (logRect !== null) ? QoLCollection.Layout.overlapArea(r, logRect, logPad) : 0;

			var otherArea = 0;
			for (i = 0; i < others.length; ++i)
			{
				otherArea += QoLCollection.Layout.overlapArea(r, others[i], 2);
			}

			var hudOverflow = Math.max(0, (r.top + _panelH) - bottomSafeY);

			// Distance from panel nearest edge to active character center
			var nearX = Math.max(r.left, Math.min(actCx, r.left + _panelW));
			var nearY = Math.max(r.top, Math.min(actCy, r.top + _panelH));
			var dx = nearX - actCx;
			var dy = nearY - actCy;
			var dist = Math.sqrt(dx * dx + dy * dy);

			return {
				left: r.left,
				top: r.top,
				score: activeArea * 10000000 + avoidArea * 5000000 + logArea * 500000 + hudOverflow * 500 + dist * 1.5 + otherArea * 0.001
			};
		};

		var best = null;
		var tryCand = function( _l, _t )
		{
			var res = scoreCand(_l, _t);
			if (best === null || res.score < best.score)
				best = res;
		};

		// 1. Directly adjacent to the active character (right, left, above, below)
		var rightX = act.left + act.width + pad;
		var leftX = act.left - _panelW - pad;
		var aboveY = act.top - _panelH - pad;
		var belowY = act.top + act.height + pad;

		tryCand(rightX, actCy - _panelH / 2);
		tryCand(leftX, actCy - _panelH / 2);
		tryCand(rightX, act.top);
		tryCand(leftX, act.top);
		tryCand(rightX, act.top + act.height - _panelH);
		tryCand(leftX, act.top + act.height - _panelH);
		tryCand(actCx - _panelW / 2, aboveY);
		tryCand(actCx - _panelW / 2, belowY);
		tryCand(act.left, aboveY);
		tryCand(act.left, belowY);
		tryCand(act.left + act.width - _panelW, aboveY);
		tryCand(act.left + act.width - _panelW, belowY);

		// 2. Expanding rings around the active character
		var radii = [70, 120, 180, 250, 330, 420];
		var dirs = [
			[1, 0], [-1, 0], [0, -1], [0, 1],
			[1, -0.5], [-1, -0.5], [1, 0.5], [-1, 0.5],
			[1, -1], [-1, -1], [1, 1], [-1, 1],
			[0.5, -1], [-0.5, -1], [0.5, 1], [-0.5, 1]
		];
		var rIdx, dIdx, rad;
		for (rIdx = 0; rIdx < radii.length; ++rIdx)
		{
			rad = radii[rIdx];
			for (dIdx = 0; dIdx < dirs.length; ++dIdx)
			{
				tryCand(actCx + dirs[dIdx][0] * rad - _panelW / 2, actCy + dirs[dIdx][1] * rad - _panelH / 2);
			}
		}

		// 3. Snap cleanly past each edge of every viable target we must avoid
		var i, obs;
		for (i = 0; i < avoid.length; ++i)
		{
			obs = avoid[i];
			tryCand(obs.left + obs.width + pad, actCy - _panelH / 2);
			tryCand(obs.left - _panelW - pad, actCy - _panelH / 2);
			tryCand(obs.left + obs.width + pad, obs.top);
			tryCand(obs.left - _panelW - pad, obs.top);
			tryCand(obs.left + obs.width + pad, obs.top + obs.height - _panelH);
			tryCand(obs.left - _panelW - pad, obs.top + obs.height - _panelH);
			tryCand(actCx - _panelW / 2, obs.top - _panelH - pad);
			tryCand(actCx - _panelW / 2, obs.top + obs.height + pad);
			tryCand(obs.left, obs.top - _panelH - pad);
			tryCand(obs.left, obs.top + obs.height + pad);
		}

		// 4. Clean screen-edge fallbacks (clear of combat log and bottom HUD)
		var belowLogY = (logRect !== null) ? (logRect.top + logRect.height + logPad) : 70;
		tryCand(_viewW - _panelW - margin, 70);
		tryCand(_viewW - _panelW - margin, Math.max(70, actCy - _panelH / 2));
		tryCand(_viewW - _panelW - margin, Math.max(70, bottomSafeY - _panelH));
		tryCand(margin, belowLogY);
		tryCand(margin, Math.max(belowLogY, bottomSafeY - _panelH));

		return best;
	}
};

QoLCollection.getCombatLogRect = function()
{
	var selectors = [
		'.tactical-screen .topbar-container .left-module-container',
		'.tactical-screen .topbar-event-log-module .l-event-logs-container',
		'.tactical-screen .topbar-event-log-module .ui-control.list'
	];

	var minL = Infinity;
	var minT = Infinity;
	var maxR = -Infinity;
	var maxB = -Infinity;
	var found = false;

	for (var i = 0; i < selectors.length; ++i)
	{
		var el = $(selectors[i]);
		if (el.length === 0 || !el.is(':visible'))
			continue;

		var off = el.offset();
		if (off === undefined || off === null)
			continue;

		var w = el.outerWidth(true);
		var h = el.outerHeight(true);
		if (w <= 0 || h <= 0)
			continue;

		found = true;
		if (off.left < minL) minL = off.left;
		if (off.top < minT) minT = off.top;
		if (off.left + w > maxR) maxR = off.left + w;
		if (off.top + h > maxB) maxB = off.top + h;
	}

	if (!found)
	{
		return {
			left: 0,
			top: 0,
			width: 360,
			height: 58
		};
	}

	return {
		left: minL,
		top: minT,
		width: maxR - minL,
		height: maxB - minT
	};
};

QoLCollection.repositionActiveTooltip = function()
{
	var tooltip = QoLCollection.getTooltipModule();
	if (tooltip === null || !tooltip.mIsVisible || tooltip.mContainer === null || tooltip.mContainer.hasClass('display-none'))
		return;

	if (typeof tooltip.QoL_avoidAbilityMenus === 'function')
	{
		tooltip.QoL_avoidAbilityMenus();
	}
};
