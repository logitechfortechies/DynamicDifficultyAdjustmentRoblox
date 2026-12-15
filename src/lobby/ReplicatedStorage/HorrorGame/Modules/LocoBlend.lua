-- LocoBlend (Dec 14 2026)
-- Switching between two looping locomotion clips used to start the new one from frame 0
-- while the old one was mid-stride, so the crossfade averaged a left-foot-forward pose
-- with a right-foot-forward pose and the legs folded to the middle for a moment.
-- Every locomotion clip (player and weapon walk / sprint / crouch / hurt, which the ally
-- NPCs share) puts the left hip fully back at 25% of its cycle, so starting the new clip
-- at the old clip's fraction of its cycle keeps the feet where they already are.
-- Used by StarterCharacterScripts.AnimationController (players) and AllyService (allies).

local LocoBlend = {}

-- fraction (0..1) of the way through its cycle a playing looped track is, or nil
function LocoBlend.phase(track: AnimationTrack?): number?
	if track and track.IsPlaying and track.Looped and track.Length > 0 then
		return (track.TimePosition / track.Length) % 1
	end
	return nil
end

-- play `track` with `fade`, starting at `phase` of its cycle when one is given
function LocoBlend.start(track: AnimationTrack, phase: number?, fade: number?)
	track:Play(fade)
	if not phase then return end
	if track.Length > 0 then
		track.TimePosition = phase * track.Length
	else
		-- the clip is still loading: line it up as soon as it has a length
		task.spawn(function()
			local t0 = os.clock()
			while track.Length == 0 and os.clock() - t0 < 1 do task.wait() end
			if track.IsPlaying and track.Length > 0 then
				track.TimePosition = phase * track.Length
			end
		end)
	end
end

return LocoBlend
