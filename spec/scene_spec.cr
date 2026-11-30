require "spec"
require "../src/garnet-lottie-scene"

it "publishes a sought frame while paused and returns only markers crossed during playback" do
  doc = Garnet::Lottie::Document.parse(File.read(["#{__DIR__}/../lib/garnet-lottie/spec/fixtures/translation.json", "#{__DIR__}/../../lottie/spec/fixtures/translation.json"].find { |path| File.exists?(path) } || "#{__DIR__}/../../lottie/spec/fixtures/translation.json"))
  world = Garnet::World.new
  actor = world.create
  player = doc.instantiate(:loop)
  player.pause
  binding = Garnet::Lottie::Scene::Binding.new(actor, player)
  events = Garnet::Animation::EventTrack.new([Garnet::Animation::Marker.new(0.25.seconds, "beat")])
  binding.seek(0.5.seconds)
  picture = actor[Garnet::Graphics::Components::Picture].drawing
  picture[0].as(Garnet::Graphics::PictureOp).transform[0, 3].should be_close(16, 0.001)
  binding.advance(1.second, events).should be_empty
  player.timeline.play
  binding.advance(2.seconds, events).map(&.value).should eq(["beat", "beat"])
  binding.install(world.schedule)
  world.schedule.advance(0.125_f32)
  player.timeline.time.get.should eq(0.625.seconds)
end

it "dispatches scheduled loop markers after publishing the sampled picture" do
  doc = Garnet::Lottie::Document.parse(File.read(["#{__DIR__}/../lib/garnet-lottie/spec/fixtures/translation.json", "#{__DIR__}/../../lottie/spec/fixtures/translation.json"].find { |path| File.exists?(path) } || "#{__DIR__}/../../lottie/spec/fixtures/translation.json"))
  world = Garnet::World.new
  actor = world.create
  player = doc.instantiate(:loop)
  binding = Garnet::Lottie::Scene::Binding.new(actor, player)
  track = Garnet::Animation::EventTrack.new([Garnet::Animation::Marker.new(0.5.seconds, "cue")])
  calls = [] of String
  binding.install(world.schedule, track) do |marker|
    actor[Garnet::Graphics::Components::Picture].drawing.should be(player.drawing.get)
    calls << marker.value
  end
  binding.seek(0.75.seconds)
  player.timeline.play
  world.schedule.advance(1.75_f32)
  calls.should eq(["cue", "cue"])
end
